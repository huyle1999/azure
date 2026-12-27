locals {
  active_rg_id   = try(module.vmss-linux[0].rg.id, module.vmss-windows[0].rg.id)
  active_rg_name = try(module.vmss-linux[0].rg.name, module.vmss-windows[0].rg.name)
  active_vmss_id = try(module.vmss-linux[0].vmss.id, module.vmss-windows[0].vmss.id)
  active_sp_id   = try(module.vmss-linux[0].service_principal.id, module.vmss-windows[0].service_principal.id)
}

# Custom Role: cho phép VMSS instance tự xóa chính nó khi ephemeral runner chạy xong
resource "azurerm_role_definition" "vmss_instance_delete" {
  name        = "VMSS Instance Delete - ${local.active_rg_name}"
  scope       = local.active_rg_id
  description = "Allows a VMSS instance to delete itself and its associated resources."

  permissions {
    actions     = ["Microsoft.Compute/virtualMachineScaleSets/delete/action"]
    not_actions = []
  }

  assignable_scopes = [local.active_rg_id]
}

resource "azurerm_role_assignment" "vmss_instance_delete" {
  scope              = local.active_vmss_id
  role_definition_id = azurerm_role_definition.vmss_instance_delete.role_definition_resource_id
  principal_id       = local.active_sp_id
  principal_type     = "ServicePrincipal"
}
