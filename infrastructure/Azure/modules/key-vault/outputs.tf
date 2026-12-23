output "key_vault" {
  value = {
    id   = azurerm_key_vault.kv.id
    name = azurerm_key_vault.kv.name
  }
}
