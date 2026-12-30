locals {
  linux_adminuser = "adminuser"
}

module "vmss-linux" {
  count  = var.vm.os_type == "linux" ? 1 : 0
  source = "../vm-linux"

  providers = {
    azurerm = azurerm
    azapi   = azapi
  }

  base_name = "gha-runner-${var.project.product}-${var.project.customer}-linux-${var.purpose}"
  stage     = var.stage
  project   = var.project
  location  = var.location
  network   = var.network

  vm = {
    size = var.vm.size
    admin = {
      username       = local.linux_adminuser
      ssh_public_key = var.vm.ssh_public_key
    }
    os_disk = {
      size_gb              = var.vm.os_disk.size_gb
      storage_account_type = var.vm.os_disk.storage_account_type
    }
    image = {
      id = "${var.vm.image.id}/versions/${var.vm.image.version}"
    }
    cloud_init_yaml = templatefile(
      "${path.module}/linux-cloud-init.yaml",
      {
        GHA_RUNNER_NAME = "azure-${var.project.product}-${var.project.customer}-linux-${var.purpose}-${var.stage}-$(hostname | tail -c 6)"
        GHA_RUNNER_LABELS = join(",", concat(
          ["azure", "linux", var.project.entity, "${var.project.product}-${var.project.customer}", var.purpose, var.stage],
          var.github_actions_runner.labels,
        ))
        GHA_RUNNER_EPHEMERAL = var.github_actions_runner.ephemeral
        GHA_REPO             = var.github_actions_runner.repo
        KV_NAME              = var.key_vault.name
        VM_USER              = local.linux_adminuser
      }
    )
    identity = { type = "SystemAssigned" }
  }

  key_vault       = { id = var.key_vault.id }
  role_assignment = var.role_assignment

  vmss = {
    instances               = var.github_actions_runner.static_pool
    ignore_changed_capacity = coalesce(var.ignore_changed_capacity, var.github_actions_runner.ephemeral)
    scale_in = {
      rule           = "OldestVM"
      force_deletion = false
    }
  }
}
