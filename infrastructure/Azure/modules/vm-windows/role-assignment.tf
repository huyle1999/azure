locals {
  role_assignment = [
    for role in var.role_assignment : role if role.scope_id != null
  ]
}

resource "azurerm_role_assignment" "custom" {
  count                = var.vm.identity.type == "UserAssigned" ? length(local.role_assignment) : 0
  scope                = local.role_assignment[count.index].scope_id
  role_definition_name = local.role_assignment[count.index].role_definition_name
  principal_id         = azurerm_user_assigned_identity.vmss[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "kv_secret_user" {
  count                = var.key_vault.id != "" && var.vm.identity.type == "UserAssigned" ? 1 : 0
  scope                = var.key_vault.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.vmss[0].principal_id
  principal_type       = "ServicePrincipal"
}