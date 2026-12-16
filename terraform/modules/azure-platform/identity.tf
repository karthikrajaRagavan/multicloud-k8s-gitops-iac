# Workload Identity: each Kubernetes service account is trusted, through a federated credential,
# to sign in as one user-assigned managed identity. No client secrets are created.

locals {
  workloads = merge(var.workloads, {
    external-secrets = {
      namespace        = var.external_secrets.namespace
      service_account  = var.external_secrets.service_account
      role_definitions = []
    }
  })

  workload_roles = merge({}, [
    for key, w in local.workloads : {
      for role in w.role_definitions : "${key}|${role}" => { workload = key, role = role }
    }
  ]...)
}

resource "azurerm_user_assigned_identity" "workload" {
  for_each = local.workloads

  name                = "${var.name}-${each.key}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = var.tags
}

resource "azurerm_federated_identity_credential" "workload" {
  for_each = local.workloads

  name                      = "${each.value.namespace}-${each.value.service_account}"
  user_assigned_identity_id = azurerm_user_assigned_identity.workload[each.key].id
  audience                  = ["api://AzureADTokenExchange"]
  issuer                    = azurerm_kubernetes_cluster.this.oidc_issuer_url
  subject                   = "system:serviceaccount:${each.value.namespace}:${each.value.service_account}"
}

# Workload roles are scoped to the platform's resource group, not the subscription.
resource "azurerm_role_assignment" "workload" {
  for_each = local.workload_roles

  scope                = azurerm_resource_group.this.id
  role_definition_name = each.value.role
  principal_id         = azurerm_user_assigned_identity.workload[each.value.workload].principal_id
}
