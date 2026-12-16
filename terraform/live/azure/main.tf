terraform {
  required_version = ">= 1.10"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.0"
    }
  }
}

locals {
  name = "${var.prefix}-${var.environment}"
  tags = merge(var.tags, {
    platform    = var.prefix
    environment = var.environment
    managed-by  = "terraform"
  })
}

provider "azurerm" {
  features {}
  subscription_id     = var.subscription_id
  storage_use_azuread = true
}

module "platform" {
  source = "../../modules/azure-platform"

  name                            = local.name
  location                        = var.location
  sku_tier                        = var.environment == "prod" ? "Standard" : "Free"
  private_cluster                 = var.private_cluster
  api_server_authorized_ip_ranges = var.api_server_authorized_ip_ranges
  general_pool                    = var.general_pool
  gpu_pool                        = var.gpu_pool
  workloads                       = var.workloads
  registry_name                   = var.registry_name
  key_vault_name                  = var.key_vault_name
  key_vault_admin_ip_ranges       = var.key_vault_admin_ip_ranges
  tags                            = local.tags
}
