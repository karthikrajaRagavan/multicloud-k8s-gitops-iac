# Image registry and secret store.

resource "azurerm_container_registry" "this" {
  name                = coalesce(var.registry_name, "${replace(var.name, "-", "")}images")
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "Standard"
  admin_enabled       = false
  tags                = var.tags
}

# Nodes pull images with the kubelet identity, not with registry passwords.
resource "azurerm_role_assignment" "kubelet_pull" {
  scope                = azurerm_container_registry.this.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.kubelet.principal_id
}

# Key Vault uses Azure RBAC, not access policies. Secret values are added with the Azure CLI
# or portal, so they never pass through Terraform state. A private endpoint is the stricter
# option; see docs/design-choices.md.
resource "azurerm_key_vault" "this" {
  name                       = coalesce(var.key_vault_name, "${var.name}-kv")
  location                   = azurerm_resource_group.this.location
  resource_group_name        = azurerm_resource_group.this.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 7
  tags                       = var.tags

  # Deny by default. The cluster reaches the vault from its NAT gateway's static IP; people who
  # add secret values connect from the listed admin ranges.
  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
    ip_rules       = concat([azurerm_public_ip.nat.ip_address], var.key_vault_admin_ip_ranges)
  }
}

resource "azurerm_role_assignment" "external_secrets" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.workload["external-secrets"].principal_id
}
