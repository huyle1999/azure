# Lộ Trình 10 Ngày Làm Chủ 100% `.github` & `infrastructure/Azure`

> **Mục tiêu:** Biến repo `azure/` (hiện tại mới ở mức AI generate chạy được) thành một dự án chuẩn Enterprise bám sát lõi kỹ thuật của `xc-ce`, đồng thời hiểu sâu 100% từng dòng code để tự tin dev trực tiếp trên `xc-ce`.
>
> **Nhịp độ gợi ý:** 1.5 – 2 giờ/ngày. Làm xong mỗi ngày tick `[x]` và chạy bước **Verify** trước khi sang ngày mới.

---

## Tổng quan 4 Giai đoạn

| Giai đoạn | Ngày | Trọng tâm | Chi phí Azure |
| :--- | :---: | :--- | :--- |
| **1. Core Terraform & RBAC** | Ngày 1 – 2 | Fix lỗi AI, Secret/KV, Identity & RBAC, Workspace/State | ~\$0 (dùng tài nguyên sẵn có) |
| **2. Network & Security (Spoke)** | Ngày 3 – 5 | NSG, Route Table (UDR), Private Endpoint + DNS, ACR | NSG/RT: \$0; PE/ACR: vài xu nếu test xong `destroy` |
| **3. Golden Image & Ephemeral Runner** | Ngày 6 – 7 | Packer + Ansible chuẩn, CI build image, tự hủy & scale VMSS | Tính theo giờ VM chạy lab |
| **4. CI/CD `.github/` & Testing** | Ngày 8 – 10 | `tfplan` artifact + Approval Gate, `git-diff-check`, `terraform test` | \$0 |

---

## Giai đoạn 1: Core Terraform, Security cơ bản & Identity (Ngày 1 – 2)

### Ngày 1: Giải phẫu code AI gen, Fix bug nền tảng & Xóa Secret hardcode
**Mục tiêu hiểu:** Cách Terraform quản lý dependency (`depends_on`), tránh race condition khi bật `encryption_at_host`, và nguyên tắc không bao giờ commit password vào Git.

- **Đọc đối chiếu trong `xc-ce`:**
  - `xc-ce/infrastructure/Azure/modules/vm-linux/vmss.tf` (cách tách `vmss` vs `vmss_ignore_capacity` và `depends_on`)
  - `xc-ce/infrastructure/Azure/modules/key-vault/main.tf` (cấu hình RBAC, purge protection, soft delete)
- **Code cần sửa/thêm trong `azure/`:**
  - [ ] Fix bug thiếu `depends_on` trong `azure/infrastructure/Azure/modules/vm-linux/vmss.tf`: thêm `depends_on = [azapi_resource_action.encryption_at_host]` vào resource `azurerm_linux_virtual_machine_scale_set.vmss_ignore_capacity`.
  - [ ] Xóa `admin_password = "LabRunner@2026!"` trong `azure/infrastructure/Azure/devops-lab/github-actions-runner.tf`.
  - [ ] Tạo `random_password` trong `devops-lab` (hoặc module `vm-windows`) và lưu tự động vào Key Vault bằng `azurerm_key_vault_secret`, truyền giá trị đó vào `vm.admin_password`.
- **Verify (Definition of Done):**
  - Chạy `terraform state list` và giải thích được từng resource đang có trong state.
  - Chạy `terraform plan` xác nhận không còn password plain-text trong file `.tf` và secret mới xuất hiện trên Azure Key Vault.

---

### Ngày 2: Hiểu 100% Identity, RBAC & Multi-Workspace (`dev` / `prd`)
**Mục tiêu hiểu:** Tại sao Linux dùng `SystemAssigned` còn Windows dùng `UserAssigned`? Tại sao phải gán role `Key Vault Secrets User` trước khi VM boot? Cách `yamldecode("${terraform.workspace}.yaml")` hoạt động.

- **Đọc đối chiếu trong `xc-ce`:**
  - `xc-ce/infrastructure/Azure/modules/vm-linux/role-assignment.tf`
  - `xc-ce/infrastructure/Azure/modules/vmss-github-actions-runner/role-assignment.tf`
  - `xc-ce/infrastructure/Azure/devops-ne/settings.tf`, `dev.yaml`, `qa.yaml`, `prd.yaml`
- **Code cần sửa/thêm trong `azure/`:**
  - [ ] Đọc kỹ và so sánh `azure/infrastructure/Azure/modules/vm-linux/role-assignment.tf` với `modules/vm-windows/role-assignment.tf` (hiểu lý do `UserAssigned` tránh được circular dependency khi `CustomScriptExtension` chạy ngay lúc tạo VMSS Windows).
  - [ ] Chuẩn hóa `azure/infrastructure/Azure/devops-lab/dev.yaml` và `prd.yaml` (ví dụ tách `vm_size`, `static_pool`, `image_version` theo từng stage thay vì hardcode trong `github-actions-runner.tf`).
  - [ ] Thử nghiệm (chỉ `plan`, không `apply`): đổi `ephemeral` từ `true` → `false`, đọc output plan để thấy Terraform phải `destroy` `vmss_ignore_capacity` và `create` `vmss`.
- **Verify:**
  - Trả lời trôi chảy 2 câu: (1) OIDC GitHub Actions → Azure hoạt động ra sao không cần client secret? (2) Managed Identity của VMSS kéo secret từ Key Vault theo luồng nào?

---

## Giai đoạn 2: Network & Security chuẩn Spoke Enterprise (Ngày 3 – 5)

### Ngày 3: Gắn NSG & Route Table (UDR) mô phỏng Spoke VNet (Miễn phí 100%)
**Mục tiêu hiểu:** Cấu trúc network của `xc-ce` trong Hub-Spoke Landing Zone: mọi subnet mới đều phải có NSG + Route Table; hiểu ưu tiên của User Defined Route (UDR) so với Azure System Route.

- **Đọc đối chiếu trong `xc-ce`:**
  - `xc-ce/infrastructure/Azure/devops-ne/network.tf` (dòng 1–75: `data` lookup VNet/NSG/RT và association)
  - `xc-ce/infrastructure/Azure/modules/vm-linux/network.tf` (dòng 20–43: gắn NSG + Route Table trong module)
- **Code cần sửa/thêm trong `azure/`:**
  - [ ] Trong `azure/infrastructure/Azure/devops-lab/network.tf`:
    - Tạo `azurerm_network_security_group` (`nsg-default-ghalab-${terraform.workspace}`): chặn Inbound từ Internet, mở Outbound `443` (HTTPS).
    - Tạo `azurerm_route_table` (`rt-default-ghalab-${terraform.workspace}`) với route mặc định (hoặc để trống).
  - [ ] Cập nhật `variables.tf` và `network.tf` trong `modules/vm-linux`, `modules/vm-windows`, và `modules/vmss-github-actions-runner` để nhận `nsg_id` và `route_table_id`, rồi tạo:
    - `azurerm_subnet_network_security_group_association`
    - `azurerm_subnet_route_table_association`
- **Verify (Bài test UDR 0 đồng):**
  - `terraform apply` thành công, runner vẫn online trên GitHub.
  - Thêm tạm 1 route vào Route Table: `address_prefix = "1.1.1.1/32"`, `next_hop_type = "None"`. Chạy job test `curl -I https://1.1.1.1` (bị timeout/drop) trong khi `curl -I https://github.com` vẫn `200 OK` → sau đó xóa route test đi.

---

### Ngày 4: Private Endpoint & Private DNS Zone cho Key Vault
**Mục tiêu hiểu:** Cách đóng cổng Public Internet của dịch vụ PaaS Azure (Key Vault) để VMSS gọi Key Vault hoàn toàn qua IP nội bộ trong VNet.

- **Đọc đối chiếu trong `xc-ce`:**
  - `xc-ce/infrastructure/Azure/modules/key-vault/network.tf` (toàn bộ file: Private Endpoint, Private DNS Zone `privatelink.vaultcore.azure.net`, A record, VNet Link)
  - `xc-ce/infrastructure/Azure/devops-ne/network.tf` (subnet `snet_basic-infra` với `service_endpoints`)
- **Code cần sửa/thêm trong `azure/`:**
  - [ ] Tạo subnet riêng `snet_basic-infra` trong `azure/infrastructure/Azure/devops-lab/network.tf`.
  - [ ] Tạo `azure/infrastructure/Azure/modules/key-vault/network.tf`:
    - `azurerm_private_endpoint` gắn vào `snet_basic-infra` với `subresource_names = ["vault"]`.
    - `azurerm_private_dns_zone` (`privatelink.vaultcore.azure.net`) + `azurerm_private_dns_zone_virtual_network_link` + `private_dns_zone_group`.
  - [ ] Bật cờ tùy chọn `enable_private_endpoint` (bool) để dễ bật test và tắt khi không dùng (tiết kiệm phí ~\$7/tháng của Private Endpoint).
- **Verify:**
  - Chạy `nslookup kv-ghalab....vault.azure.net` từ bên trong VMSS runner → phải phân giải ra IP private `10.10.x.x` thay vì IP public của Azure.
  - Tắt `public_network_access_enabled = false` trên Key Vault và kiểm tra runner vẫn lấy được secret bình thường.

---

### Ngày 5: Module Azure Container Registry (ACR) & Outbound Access
**Mục tiêu hiểu:** Cách quản lý Docker registry nội bộ trên Azure + cấp quyền `AcrPull` qua Managed Identity (không dùng admin password) + hiểu thay đổi `default_outbound_access_enabled = false` của Azure.

- **Đọc đối chiếu trong `xc-ce`:**
  - `xc-ce/infrastructure/Azure/modules/container-registry/main.tf`
  - `xc-ce/infrastructure/Azure/modules/container-registry/network.tf`
  - `xc-ce/infrastructure/Azure/modules/container-registry/image-cache.tf`
  - `xc-ce/infrastructure/Azure/devops-ne/container-registry.tf`
- **Code cần sửa/thêm trong `azure/`:**
  - [ ] Tạo module mới `azure/infrastructure/Azure/modules/container-registry/` (SKU `Basic` cho rẻ) và gọi từ `devops-lab/container-registry.tf`.
  - [ ] Gán role `AcrPull` cho Managed Identity của Linux VMSS trên ACR (qua `role_assignment` của module `vmss-github-actions-runner`).
  - [ ] *(Thực hành hiểu sâu)* Thử đặt `default_outbound_access_enabled = false` trên 1 subnet test để thấy vì sao subnet không ra được Internet nếu không có NAT Gateway hoặc Hub Firewall.
- **Verify:**
  - Trong workflow chạy trên self-hosted Linux runner, chạy `az acr login --name <acr_name>` bằng Managed Identity (không cần secret) thành công.

---

## Giai đoạn 3: Golden Image (Packer/Ansible) & Ephemeral Runner (Ngày 6 – 7)

### Ngày 6: Nâng cấp Golden Image thật & Tự động hóa Packer bằng GitHub Actions
**Mục tiêu hiểu:** Phân tách rạch ròi **Build-time (Packer + Ansible)** vs **Boot-time (`cloud-init` / `CustomScriptExtension`)** để VMSS scale lên trong vài chục giây thay vì vài phút.

- **Đọc đối chiếu trong `xc-ce`:**
  - `xc-ce/infrastructure/Azure/ansible/playbooks/setup-vm-github-actions-runner.yaml`
  - `xc-ce/infrastructure/Azure/ansible/roles/docker/tasks/`
  - `xc-ce/infrastructure/Azure/ansible/roles/github-actions-runner/templates/gha-runner-install.sh.j2`
  - `xc-ce/infrastructure/Azure/ansible/roles/github-actions-runner/templates/hooks/` (cơ chế cleanup workspace/docker sau mỗi job)
- **Code cần sửa/thêm trong `azure/`:**
  - [ ] Cập nhật `azure/infrastructure/Azure/ansible/playbooks/setup-linux-runner.yaml`: cài sẵn `azure-cli`, `docker`, và tải sẵn binary `actions-runner` vào `/opt/actions-runner` ngay lúc build image.
  - [ ] Rút gọn `azure/infrastructure/Azure/modules/vmss-github-actions-runner/linux-cloud-init.yaml`: xóa bước cài `az-cli` và tải `actions-runner`, chỉ giữ lại bước lấy token và chạy `./config.sh` + `./svc.sh start`.
  - [ ] Tạo workflow `azure/.github/workflows/build-packer-image.yaml` (`workflow_dispatch` nhận input `os` và `image_version`, đăng nhập Azure bằng OIDC rồi chạy `packer build`).
- **Verify:**
  - Chạy workflow build image version `1.0.1` lên Compute Gallery, đổi `version = "1.0.1"` trong Terraform, đo thời gian boot từ lúc tạo VMSS đến lúc runner `Idle` trên GitHub.

---

### Ngày 7: Khép kín vòng đời Ephemeral Runner & Auto-scale VMSS
**Mục tiêu hiểu:** Tại sao `xc-ce` cần `ignore_changes = [instances]` trên VMSS, cách instance tự xóa chính nó sau khi chạy xong 1 job ephemeral, và cách scale VMSS từ GitHub Actions.

- **Đọc đối chiếu trong `xc-ce`:**
  - `xc-ce/infrastructure/Azure/ansible/roles/vmss-delete-instance/files/az-vmss-delete-instance.sh`
  - `xc-ce/infrastructure/Azure/ansible/roles/vmss-delete-instance/templates/az-vmss-delete-instance.service.j2`
  - `xc-ce/infrastructure/Azure/ansible/roles/health-check/files/health-service.py`
  - `xc-ce/.github/workflows/call-azure-vmss-scale.yaml`
- **Code cần sửa/thêm trong `azure/`:**
  - [ ] Cấp quyền RBAC cần thiết (tối thiểu `Virtual Machine Contributor` scope đúng VMSS) cho Managed Identity của runner để nó có thể tự xóa chính instance của mình (hoặc dùng `health-check` + Azure VMSS Automatic Instance Repairs).
  - [ ] Thêm script/systemd hook chạy sau khi service GitHub Actions Runner kết thúc (khi `--ephemeral` thoát sau 1 job): đọc `instanceId` từ Azure IMDS (`http://169.254.169.254/metadata/instance`) và gọi `az vmss delete-instances`.
  - [ ] Tạo workflow `azure/.github/workflows/scale-vmss.yaml` (học theo `call-azure-vmss-scale.yaml`) để scale VMSS tăng/giảm instance qua OIDC.
- **Verify:**
  - Chạy `test-vmss-matrix.yaml` **2 lần liên tiếp**: sau lần 1, kiểm tra trên Azure Portal thấy instance cũ bị xóa và instance mới được tạo (hoặc scale lên) để nhận lần 2.

---

## Giai đoạn 4: CI/CD `.github/` Chuẩn Enterprise & Testing (Ngày 8 – 10)

### Ngày 8: Nâng cấp Pipeline Terraform chuẩn Production (`tfplan` + Approval Gate + Lock Safety)
**Mục tiêu hiểu:** Đảm bảo 100% những gì reviewer duyệt là những gì được apply; không bị race condition state lock; xử lý an toàn khi workflow bị cancel giữa chừng.

- **Đọc đối chiếu trong `xc-ce`:**
  - `xc-ce/.github/actions/terraform-plan/action.yaml` (post PR comment + `if: cancelled()` force-unlock)
  - `xc-ce/.github/actions/terraform-apply/action.yaml` (apply đúng planfile + `-lock-timeout=300s` + force-unlock)
  - `xc-ce/.github/workflows/pr-develop.yaml` & `merge_group.yaml` (cấu hình `concurrency`, `permissions`, `environment`)
- **Code cần sửa/thêm trong `azure/`:**
  - [ ] Nâng cấp `azure/.github/actions/terraform-plan/action.yml`:
    - Xuất `tfplan` và `tfplan.txt`, post PR comment hiển thị diff bằng `actions/github-script` (khi chạy trên PR).
    - Upload `tfplan` bằng `actions/upload-artifact` với `retention-days: 1`.
  - [ ] Nâng cấp `azure/.github/actions/terraform-apply/action.yaml`:
    - Download `tfplan` bằng `actions/download-artifact`.
    - Đổi `terraform apply -auto-approve` → `terraform apply -no-color -input=false -lock-timeout=300s tfplan`.
  - [ ] Cập nhật `azure/.github/workflows/push-develop.yaml` (và `call-terraform.yaml`):
    - Tách 2 job: `Plan` → `Apply` (`needs: Plan`, gắn `environment: Azure/dev` có Required Reviewers).
    - Thêm `concurrency: group: terraform-devops-lab-dev, cancel-in-progress: false` (không cancel ngang job `apply`!).
- **Verify:**
  - Mở PR sửa 1 tag → thấy bot comment plan lên PR.
  - Merge PR → job `Plan` chạy xong → job `Apply` dừng chờ Approval Gate → bấm Approve → `Apply` chạy đúng file `tfplan` đã tải về.

---

### Ngày 9: Change Detection (`git-diff-check`) & Cấu trúc Multi-Project
**Mục tiêu hiểu:** Cách `xc-ce` vận hành 1 repo cho nhiều dự án Azure (`devops-ne`, `pk-volvo`, `cgw-toyota`) mà không chạy Terraform thừa cho dự án không bị sửa.

- **Đọc đối chiếu trong `xc-ce`:**
  - `xc-ce/.github/actions/git-diff-check/action.yaml`
  - `xc-ce/.github/workflows/pr-develop.yaml` (job `Check_Changes` và điều kiện `if: contains(needs.Check_Changes.outputs.changes, ...)`)
  - `xc-ce/infrastructure/Azure/templates/github-actions-runners/`
- **Code cần sửa/thêm trong `azure/`:**
  - [ ] Thêm composite action `azure/.github/actions/git-diff-check/action.yaml` (hoặc dùng `dorny/paths-filter` pin theo commit SHA).
  - [ ] Cập nhật `pr-develop.yml` và `push-develop.yaml`:
    - Chỉ chạy Terraform khi có thay đổi trong `infrastructure/Azure/devops-lab/` hoặc `infrastructure/Azure/modules/`.
    - Nếu chỉ sửa `README.md` hoặc `LEARNING_ROADMAP.md` → job Terraform được skip tự động.
  - [ ] Thêm file `azure/.github/CODEOWNERS` bảo vệ `/infrastructure/` và `/.github/`.
- **Verify:**
  - Tạo 1 PR chỉ sửa file `.md` → job `Verify_Terraform_Config` tự động skipped.
  - Tạo 1 PR sửa file trong `modules/vm-linux/` → job `Verify_Terraform_Config` tự động chạy.

---

### Ngày 10: Viết Terraform Unit Tests (`*.tftest.hcl`) & Diễn tập thực chiến
**Mục tiêu hiểu:** Kiểm thử logic module Terraform (naming, CIDR, `ignore_changed_capacity`, validation rules) mà không cần tạo tài nguyên thật; thực hành xử lý sự cố Production (drift, stale plan).

- **Đọc đối chiếu trong `xc-ce`:**
  - `xc-ce/infrastructure/Azure/modules/vm-linux/tests/vmss-capacity.tftest.hcl`
  - `xc-ce/infrastructure/Azure/modules/vmss-github-actions-runner/tests/capacity-defaults.tftest.hcl`
- **Code cần sửa/thêm trong `azure/`:**
  - [ ] Tạo `azure/infrastructure/Azure/modules/vm-linux/tests/vmss-capacity.tftest.hcl` dùng `mock_provider "azurerm"` và `mock_provider "azapi"` để assert:
    - Khi `ignore_changed_capacity = true` → tạo `vmss_ignore_capacity`, không tạo `vmss`.
    - Khi `ignore_changed_capacity = false` → tạo `vmss`.
  - [ ] Tạo `azure/infrastructure/Azure/modules/vm-windows/tests/win-prefix.tftest.hcl` để assert `win_prefix` luôn `<= 9` ký tự (giới hạn của Azure Windows VMSS).
  - [ ] Thêm bước chạy `terraform test` vào PR workflow `azure/.github/workflows/pr-develop.yml`.
- **Verify (Diễn tập sự cố):**
  - Chạy `terraform test` pass 100% ở local và trên GitHub Actions PR.
  - **Test Drift & Stale Plan**: Cho chạy `Plan` trên workflow, trong lúc workflow đang dừng ở Approval Gate, lên Azure Portal sửa tay 1 tag của Resource Group → bấm Approve → quan sát xem Terraform xử lý/báo lỗi ra sao.

---

## Checklist Tổng Kết (Khi xong cả 10 ngày)

- [ ] Hiểu rõ từng dòng trong `azure/.github/` và biết ánh xạ 1-1 sang các workflow tương ứng trong `xc-ce/.github/`.
- [ ] Tự giải thích được toàn bộ sơ đồ luồng: **GitHub OIDC → Terraform State (Storage) → VNet/Subnet + NSG + Route Table → Private Endpoint (Key Vault / ACR) → Packer/Ansible Golden Image (Compute Gallery) → Ephemeral VMSS Runner (Managed Identity) → Self-delete & Scale**.
- [ ] Sẵn sàng nhận task tạo/sửa module hoặc onboarding dự án mới trong `xc-ce/infrastructure/Azure/`.
