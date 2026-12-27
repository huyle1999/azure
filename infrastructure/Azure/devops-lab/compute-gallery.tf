resource "azurerm_shared_image" "gha_runner_ubuntu" {
  name                = "vmi-gha-runner-linux"
  gallery_name        = module.compute_gallery.cg.name
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  os_type             = "Linux"
  hyper_v_generation  = "V2"

  identifier {
    publisher = "GhaLab"
    offer     = "gha-runner"
    sku       = "ubuntu-2404"
  }
}

resource "azurerm_shared_image" "gha_runner_windows" {
  name                = "vmi-gha-runner-windows"
  gallery_name        = module.compute_gallery.cg.name
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  os_type             = "Windows"
  hyper_v_generation  = "V2"

  identifier {
    publisher = "GhaLab"
    offer     = "gha-runner"
    sku       = "win-2022"
  }
}
