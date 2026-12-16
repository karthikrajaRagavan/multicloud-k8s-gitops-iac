# The same output names exist in every cloud module, so the GitOps layer does not need to know
# which cloud a cluster runs on.

data "aws_region" "current" {}

output "cluster_name" {
  description = "Name of the Kubernetes cluster."
  value       = aws_eks_cluster.this.name
}

output "kubeconfig_command" {
  description = "Command that adds the cluster to your local kubeconfig."
  value       = "aws eks update-kubeconfig --name ${aws_eks_cluster.this.name} --region ${data.aws_region.current.region}"
}

output "registry_url" {
  description = "Image registry prefix for docker push and for Helm image.repository."
  value       = length(aws_ecr_repository.this) > 0 ? dirname(values(aws_ecr_repository.this)[0].repository_url) : null
}

output "service_account_annotations" {
  description = "Annotations to put on each Kubernetes service account, keyed by workload. Pod Identity needs none."
  value       = merge({ for key in keys(var.workloads) : key => {} }, { external-secrets = {} })
}

output "pod_labels" {
  description = "Extra pod labels each workload needs for its identity. None on EKS."
  value       = merge({ for key in keys(var.workloads) : key => {} }, { external-secrets = {} })
}

output "secret_store_provider" {
  description = "The provider block for the External Secrets ClusterSecretStore."
  value = {
    aws = {
      service = "SecretsManager"
      region  = data.aws_region.current.region
    }
  }
}
