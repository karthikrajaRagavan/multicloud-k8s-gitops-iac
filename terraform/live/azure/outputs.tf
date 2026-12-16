output "kubeconfig_command" {
  description = "Command that adds the cluster to your local kubeconfig."
  value       = module.platform.kubeconfig_command
}

output "registry_url" {
  description = "Image registry prefix."
  value       = module.platform.registry_url
}

# The cluster-specific half of gitops/clusters/<cluster>.yaml. Run
#   terraform output -raw gitops_cluster_values
# and paste the result into the cluster file. The same shape comes out of every cloud.
output "gitops_cluster_values" {
  description = "Values for the GitOps cluster file."
  value = yamlencode({
    externalSecrets = {
      serviceAccount = { annotations = module.platform.service_account_annotations["external-secrets"] }
      podLabels      = module.platform.pod_labels["external-secrets"]
    }
    platformConfig = {
      secretStore = { provider = module.platform.secret_store_provider }
    }
    aiService = {
      image          = { repository = "${module.platform.registry_url}/ai-service" }
      serviceAccount = { annotations = module.platform.service_account_annotations["ai-service"] }
      podLabels      = module.platform.pod_labels["ai-service"]
    }
  })
}
