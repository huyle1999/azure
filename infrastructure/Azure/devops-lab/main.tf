terraform {
  required_version = ">= 1.9.0"
  backend "azurerm" {
    resource_group_name  = "rg-tfstate-lab"
    storage_account_name = "sttfstatelab17644"
    container_name       = "tfstate"
    key                  = "ghalab.tfstate" # TF-2: Tự tách theo workspace
  }
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "=4.74.0" }
    azapi   = { source = "azure/azapi", version = "=2.10.0" }
  }
}

provider "azurerm" {
  features {}
  use_oidc        = true
  subscription_id = local.stage.subscription_id
}

provider "azapi" {}

resource "azurerm_resource_group" "rg" {
  name     = "rg-${local.base_name}-${terraform.workspace}"
  location = local.location
}

resource "random_integer" "suffix" {
  min = 100
  max = 999
}

module "key_vault" {
  source              = "../modules/key-vault"
  base_name           = "${local.base_name}${random_integer.suffix.result}"
  stage               = terraform.workspace
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
}

module "compute_gallery" {
  source              = "../modules/compute-gallery"
  base_name           = local.base_name
  stage               = terraform.workspace
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
}
