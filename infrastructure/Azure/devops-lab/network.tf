resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-${local.base_name}-${terraform.workspace}"
  address_space       = ["10.10.0.0/16"]
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
}

resource "azurerm_subnet" "runners" {
  name                 = "snet-runners"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = [cidrsubnet("10.10.0.0/16", 8, 1)] # 10.10.1.0/24
}
