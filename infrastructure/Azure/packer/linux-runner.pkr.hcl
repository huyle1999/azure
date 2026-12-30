packer {
  required_plugins {
    azure   = { source = "github.com/hashicorp/azure", version = "~> 2.2" }
    ansible = { source = "github.com/hashicorp/ansible", version = "~> 1.1" }
  }
}

variable "subscription_id" {
  type = string
}
variable "image_version" {
  type    = string
  default = "1.0.0"
}

source "azure-arm" "ubuntu" {
  use_azure_cli_auth = true
  subscription_id    = var.subscription_id
  managed_image_name                = "packer-linux-runner"
  managed_image_resource_group_name = "rg-ghalab-dev"
  location                          = "eastasia"
  vm_size                           = "Standard_B2als_v2"

  os_type         = "Linux"
  image_publisher = "Canonical"
  image_offer     = "ubuntu-24_04-lts"
  image_sku       = "server"

  # PK-3: Đẩy thẳng vào Azure Compute Gallery
  shared_image_gallery_destination {
    subscription        = var.subscription_id
    resource_group      = "rg-ghalab-dev"
    gallery_name        = "cg_ghalab_dev"
    image_name          = "vmi-gha-runner-linux"
    image_version       = var.image_version
    replication_regions = ["eastasia"]
  }
}

build {
  sources = ["source.azure-arm.ubuntu"]

  provisioner "ansible" {
    playbook_file = "../ansible/playbooks/setup-linux-runner.yaml"
    user          = "packer" # <--- Thêm dòng này!
  
    ansible_env_vars = [
      "ANSIBLE_LOCAL_TEMP=/mnt/packer-data/ansible",
      "ANSIBLE_REMOTE_TEMP=/tmp/ansible"
    ]
    extra_arguments = [
      "-e", "ansible_ssh_transfer_method=piped",
      "--become",
      "--become-user=root"
    ] # fixx
  }
  # Bắt buộc sysprep/deprovision trên Linux trước khi chụp ảnh
  provisioner "shell" {
    inline          = ["/usr/sbin/waagent -force -deprovision+user && export HISTSIZE=0 && sync"]
    execute_command = "chmod +x {{ .Path }}; {{ .Vars }} sudo -E sh '{{ .Path }}'"
  }
}
