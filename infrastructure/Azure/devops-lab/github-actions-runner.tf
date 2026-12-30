locals {
  gha_repo = "huyle1999/my-azure-gha-platform"
}

module "gha-runner-linux" {
  source = "../modules/vmss-github-actions-runner"
  providers = {
    azurerm = azurerm
    azapi   = azapi
  }

  project  = local.project
  purpose  = "default"
  stage    = terraform.workspace
  location = local.location

  network = {
    resource_group_name = azurerm_resource_group.rg.name
    vnet = {
      name          = azurerm_virtual_network.vnet.name
      address_space = tolist(azurerm_virtual_network.vnet.address_space)[0]
    }
    subnet = {
      create = true
      size   = local.subnets.standard_size
      netnum = local.subnets.github_actions_runner.linux_default
    }
  }

  key_vault = {
    id   = module.key_vault.key_vault.id
    name = module.key_vault.key_vault.name
  }

  vm = {
    size           = "Standard_B2als_v2"
    ssh_public_key = local.ssh_public_key
    os_type        = "linux"
    os_disk        = { size_gb = 32 }
    image          = { id = azurerm_shared_image.gha_runner_ubuntu.id, version = "1.0.0" }
  }

  github_actions_runner = {
    static_pool = 1
    repo        = local.gha_repo
    labels      = ["ghalab-vmss"]
    ephemeral   = true
  }
}

module "gha-runner-windows" {
  source = "../modules/vmss-github-actions-runner"
  providers = {
    azurerm = azurerm
    azapi   = azapi
  }

  project  = local.project
  purpose  = "default"
  stage    = terraform.workspace
  location = local.location

  network = {
    resource_group_name = azurerm_resource_group.rg.name
    vnet = {
      name          = azurerm_virtual_network.vnet.name
      address_space = tolist(azurerm_virtual_network.vnet.address_space)[0]
    }
    subnet = {
      create = true
      size   = local.subnets.standard_size
      netnum = local.subnets.github_actions_runner.windows_default
    }
  }

  key_vault = {
    id   = module.key_vault.key_vault.id
    name = module.key_vault.key_vault.name
  }

  vm = {
    size           = "Standard_B2als_v2"
    admin_password = "LabRunner@2026!"
    os_type        = "windows"
    os_disk        = { size_gb = 128 }
    image          = { id = azurerm_shared_image.gha_runner_windows.id, version = "1.0.0" }
  }

  github_actions_runner = {
    static_pool = 1
    repo        = local.gha_repo
    labels      = ["ghalab-vmss"]
    ephemeral   = true
  }
}
