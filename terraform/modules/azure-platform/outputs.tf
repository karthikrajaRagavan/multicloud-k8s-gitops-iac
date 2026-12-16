# The same output names exist in every cloud module, so the GitOps layer does not need to know
# which cloud a cluster runs on.

output "cluster_name" {
  description = "Name of the Kubernetes cluster."
  value       = azurerm_kubernetes_cluster.this.name
}

output "kubeconfig_command" {
  description = "Command that adds the cluster to your local kubeconfig."
  value       = "az aks get-credentials --name ${azurerm_kubernetes_cluster.this.name} --resource-group ${azurerm_resource_group.this.name}"
}

output "registry_url" {
  description = "Image registry prefix for docker push and for Helm image.repository."
  value       = azurerm_container_registry.this.login_server
}

output "service_account_annotations" {
  description = "Annotations to put on each Kubernetes service account, keyed by workload."
  value = {
    for key, id in azurerm_user_assigned_identity.workload : key => {
      "azure.workload.identity/client-id" = id.client_id
      "azure.workload.identity/tenant-id" = data.azurerm_client_config.current.tenant_id
    }
  }
}

output "pod_labels" {
  description = "Extra pod labels each workload needs for its identity. AKS injects the token only into labelled pods."
  value = {
    for key in keys(azurerm_user_assigned_identity.workload) : key => {
      "azure.workload.identity/use" = "true"
    }
  }
}

output "secret_store_provider" {
  description = "The provider block for the External Secrets ClusterSecretStore."
  value = {
    azurekv = {
      vaultUrl = azurerm_key_vault.this.vault_uri
      authType = "WorkloadIdentity"
      serviceAccountRef = {
        name      = var.external_secrets.service_account
        namespace = var.external_secrets.namespace
      }
    }
  }
}
