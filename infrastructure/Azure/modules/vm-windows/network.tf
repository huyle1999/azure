resource "azurerm_subnet" "vm_subnet" {
  count = var.network.subnet.create ? 1 : 0

  name = "${
    var.network.subnet.name != null
    ? "snet_${trimprefix(var.network.subnet.name, "snet_")}"
    : "snet-vm_${var.base_name}"
  }_${var.stage}"

  resource_group_name  = var.network.resource_group_name
  virtual_network_name = var.network.vnet.name
  address_prefixes = [
    cidrsubnet(
      var.network.vnet.address_space,
      var.network.subnet.size - tonumber(split("/", var.network.vnet.address_space)[1]),
      var.network.subnet.netnum,
    )
  ]
}

data "azurerm_subnet" "existing_subnet" {
  count                = var.network.subnet.create ? 0 : 1
  name                 = var.network.subnet.name
  resource_group_name  = var.network.resource_group_name
  virtual_network_name = var.network.vnet.name
}
