# Offline tests: the AzureRM provider is mocked, so nothing is created and no credentials are used.
#   terraform init && terraform test
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000000"
    }
  }

  mock_resource "azurerm_resource_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/platform-dev-rg"
    }
  }

  mock_resource "azurerm_virtual_network" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/platform-dev-rg/providers/Microsoft.Network/virtualNetworks/platform-dev-vnet"
    }
  }

  mock_resource "azurerm_subnet" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/platform-dev-rg/providers/Microsoft.Network/virtualNetworks/platform-dev-vnet/subnets/nodes"
    }
  }

  mock_resource "azurerm_public_ip" {
    defaults = {
      id         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/platform-dev-rg/providers/Microsoft.Network/publicIPAddresses/platform-dev-nat"
      ip_address = "203.0.113.10"
    }
  }

  mock_resource "azurerm_nat_gateway" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/platform-dev-rg/providers/Microsoft.Network/natGateways/platform-dev-nat"
    }
  }

  mock_resource "azurerm_user_assigned_identity" {
    defaults = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/platform-dev-rg/providers/Microsoft.ManagedIdentity/userAssignedIdentities/mock"
      client_id    = "00000000-0000-0000-0000-000000000001"
      principal_id = "00000000-0000-0000-0000-000000000002"
    }
  }

  mock_resource "azurerm_kubernetes_cluster" {
    defaults = {
      id              = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/platform-dev-rg/providers/Microsoft.ContainerService/managedClusters/platform-dev"
      oidc_issuer_url = "https://oidc.example.com/issuer/"
    }
  }

  mock_resource "azurerm_container_registry" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/platform-dev-rg/providers/Microsoft.ContainerRegistry/registries/platformdevimages"
    }
  }

  mock_resource "azurerm_key_vault" {
    defaults = {
      id        = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/platform-dev-rg/providers/Microsoft.KeyVault/vaults/platform-dev-kv"
      vault_uri = "https://platform-dev-kv.vault.azure.net/"
    }
  }
}

variables {
  name = "platform-dev"
  workloads = {
    ai-service = {
      namespace       = "ai-service"
      service_account = "ai-service"
    }
  }
}

run "defaults" {
  command = apply

  assert {
    condition     = azurerm_kubernetes_cluster.this.workload_identity_enabled && azurerm_kubernetes_cluster.this.oidc_issuer_enabled
    error_message = "Workload Identity and the OIDC issuer must be on."
  }

  assert {
    condition     = azurerm_kubernetes_cluster.this.local_account_disabled
    error_message = "Local admin accounts must be off; sign-in goes through Entra ID."
  }

  assert {
    condition     = azurerm_federated_identity_credential.workload["ai-service"].subject == "system:serviceaccount:ai-service:ai-service"
    error_message = "The federated credential must trust exactly the workload's service account."
  }

  assert {
    condition     = output.pod_labels["ai-service"]["azure.workload.identity/use"] == "true"
    error_message = "AKS pods must carry the workload identity label."
  }

  assert {
    condition     = length(azurerm_kubernetes_cluster_node_pool.gpu) == 0
    error_message = "The GPU pool must be off unless asked for."
  }

  assert {
    condition     = azurerm_key_vault.this.network_acls[0].default_action == "Deny" && contains(azurerm_key_vault.this.network_acls[0].ip_rules, "203.0.113.10")
    error_message = "Key Vault must deny by default and allow the cluster's NAT IP."
  }
}

run "gpu_pool_on_request" {
  command = apply

  variables {
    gpu_pool = { enabled = true }
  }

  assert {
    condition     = azurerm_kubernetes_cluster_node_pool.gpu[0].min_count == 0 && contains(azurerm_kubernetes_cluster_node_pool.gpu[0].node_taints, "nvidia.com/gpu=present:NoSchedule")
    error_message = "The GPU pool must scale from zero and carry the GPU taint."
  }
}
