# The same output names exist in every cloud module, so the GitOps layer does not need to know
# which cloud a cluster runs on.

output "cluster_name" {
  description = "Name of the Kubernetes cluster."
  value       = google_container_cluster.this.name
}

output "kubeconfig_command" {
  description = "Command that adds the cluster to your local kubeconfig."
  value       = "gcloud container clusters get-credentials ${google_container_cluster.this.name} --region ${var.region} --project ${var.project_id}"
}

output "registry_url" {
  description = "Image registry prefix for docker push and for Helm image.repository."
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images.repository_id}"
}

output "service_account_annotations" {
  description = "Annotations to put on each Kubernetes service account, keyed by workload."
  value = {
    for key, sa in google_service_account.workload : key => {
      "iam.gke.io/gcp-service-account" = sa.email
    }
  }
}

output "pod_labels" {
  description = "Extra pod labels each workload needs for its identity. None on GKE."
  value       = { for key in keys(google_service_account.workload) : key => {} }
}

output "secret_store_provider" {
  description = "The provider block for the External Secrets ClusterSecretStore."
  value = {
    gcpsm = {
      projectID = var.project_id
    }
  }
}
