output "rg" {
  value = {
    id   = azurerm_resource_group.rg.id
    name = azurerm_resource_group.rg.name
  }
}

output "vmss" {
  value = {
    id       = local.active_vmss.id
    name     = local.active_vmss.name
    identity = local.active_vmss.identity
  }
}

output "subnet" {
  value = {
    id   = try(azurerm_subnet.vm_subnet[0].id, data.azurerm_subnet.existing_subnet[0].id)
    name = try(azurerm_subnet.vm_subnet[0].name, data.azurerm_subnet.existing_subnet[0].name)
  }
}

output "service_principal" {
  value = {
    id = (
      var.vm.identity.type == "UserAssigned"
      ? azurerm_user_assigned_identity.vmss[0].principal_id
      : local.active_vmss.identity[0].principal_id
    )
    type = local.active_vmss.identity[0].type
  }
}