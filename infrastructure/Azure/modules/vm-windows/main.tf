terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "=4.74.0"
    }
    azapi = {
      source  = "azure/azapi"
      version = "=2.10.0"
    }
  }
}

locals {
  tags = merge(
    {
      purpose = "vm"
      stage   = var.stage
    },
    var.project,
    var.tags,
  )
  base_name_and_stage = "${var.base_name}_${var.stage}"
}

data "azurerm_client_config" "current" {}

resource "azurerm_user_assigned_identity" "vmss" {
  count               = var.vm.identity.type == "UserAssigned" ? 1 : 0
  name                = "id-vmss_${local.base_name_and_stage}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  tags                = local.tags
}

resource "azurerm_resource_group" "rg" {
  name = "${
    var.resource_group_name != null
    ? "rg_${trimprefix(var.resource_group_name, "rg_")}"
    : "rg-vmss_${var.base_name}"
  }_${var.stage}"
  tags     = local.tags
  location = var.location
}

# Giống pmt: dùng azapi đăng ký feature EncryptionAtHost trên Subscription
resource "azapi_resource_action" "encryption_at_host" {
  count                  = var.vm.encryption_at_host ? 1 : 0
  type                   = "Microsoft.Compute/features@2021-07-01"
  resource_id            = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/providers/Microsoft.Features/providers/Microsoft.Compute/features/EncryptionAtHost"
  action                 = "register"
  method                 = "POST"
  response_export_values = ["*"]
  depends_on             = [data.azurerm_client_config.current]
}
