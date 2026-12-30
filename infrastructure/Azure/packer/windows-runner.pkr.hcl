variable "subscription_id" {
  type = string
}

variable "image_version" {
  type    = string
  default = "1.0.0"
}
source "azure-arm" "windows" {
  use_azure_cli_auth = true
  subscription_id    = var.subscription_id
  location           = "eastasia"
  vm_size            = "Standard_B2als_v2"

  os_type         = "Windows"
  image_publisher = "MicrosoftWindowsServer"
  image_offer     = "WindowsServer"
  image_sku       = "2022-datacenter-azure-edition"

  communicator   = "winrm"
  winrm_use_ssl  = true
  winrm_insecure = true
  winrm_timeout  = "5m"
  winrm_username = "packer"

  shared_image_gallery_destination {
    subscription        = var.subscription_id
    resource_group      = "rg-ghalab-dev"
    gallery_name        = "cg_ghalab_dev"
    image_name          = "vmi-gha-runner-windows"
    image_version       = var.image_version
    replication_regions = ["eastasia"]
  }
}

build {
  sources = ["source.azure-arm.windows"]

  # 1. Bật WinRM Basic Auth trực tiếp bằng kết nối Packer đang có
  provisioner "powershell" {
    inline = [
      "Set-Item -Path WSMan:\\localhost\\Service\\Auth\\Basic -Value $true"
    ]
  }

  # 2. Chạy Ansible với đầy đủ user + cấu hình WinRM
  provisioner "ansible" {
    playbook_file = "../ansible/playbooks/setup-windows-runner.yaml"
    user          = "packer"
    use_proxy     = false
    extra_arguments = [
      "-e", "ansible_user=packer",
      "-e", "ansible_connection=winrm",
      "-e", "ansible_winrm_scheme=https",
      "-e", "ansible_winrm_server_cert_validation=ignore",
      "-e", "ansible_winrm_transport=basic"
    ]
  }

  # 3. Sysprep (lưu ý: chỉ dùng 2 dấu \\ thay vì 4 dấu \\\\)
  provisioner "powershell" {
    inline = [
      "& $env:SystemRoot\\System32\\Sysprep\\Sysprep.exe /oobe /generalize /quiet /quit /mode:vm",
      "while($true) { $imageState = Get-ItemProperty HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Setup\\State | Select ImageState; if($imageState.ImageState -ne 'IMAGE_STATE_GENERALIZE_RESEAL_TO_OOBE') { Write-Output $imageState.ImageState; Start-Sleep -s 10 } else { break } }"
    ]
  }
}
