terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "=4.74.0" # TF-1: Pin cứng version giống pmt
    }
  }
}

resource "azurerm_shared_image_gallery" "cg" {
  name                = "cg_${replace(var.base_name, "-", "_")}_${var.stage}"
  resource_group_name = var.resource_group_name
  location            = var.location
  description         = "Shared Compute Gallery for GHA Runners"
}
