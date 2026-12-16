# Offline tests: the Google provider is mocked, so nothing is created and no credentials are used.
#   terraform init && terraform test
mock_provider "google" {
  mock_resource "google_service_account" {
    defaults = {
      name  = "projects/my-project/serviceAccounts/mock@my-project.iam.gserviceaccount.com"
      email = "mock@my-project.iam.gserviceaccount.com"
    }
  }

  mock_resource "google_compute_network" {
    defaults = {
      id = "projects/my-project/global/networks/platform-dev-vpc"
    }
  }

  mock_resource "google_compute_subnetwork" {
    defaults = {
      id = "projects/my-project/regions/us-central1/subnetworks/platform-dev-nodes"
    }
  }

  mock_resource "google_container_cluster" {
    defaults = {
      id = "projects/my-project/locations/us-central1/clusters/platform-dev"
    }
  }
}

variables {
  project_id = "my-project"
  name       = "platform-dev"
  workloads = {
    ai-service = {
      namespace       = "ai-service"
      service_account = "ai-service"
      project_roles   = ["roles/aiplatform.user"]
    }
  }
  secret_names = ["api-key"]
}

run "defaults" {
  command = apply

  assert {
    condition     = length(google_container_node_pool.gpu) == 0
    error_message = "The GPU pool must be off unless asked for."
  }

  assert {
    condition     = google_container_cluster.this.private_cluster_config[0].enable_private_nodes
    error_message = "Nodes must not have public IPs."
  }

  assert {
    condition     = google_service_account_iam_member.workload_identity["ai-service"].member == "serviceAccount:my-project.svc.id.goog[ai-service/ai-service]"
    error_message = "The Kubernetes service account must be bound to its Google service account."
  }

  assert {
    condition     = contains(keys(google_service_account.workload), "external-secrets")
    error_message = "External Secrets Operator always gets its own identity."
  }

  assert {
    condition     = length(google_secret_manager_secret_iam_member.external_secrets) == 1
    error_message = "External Secrets Operator must be able to read each platform secret."
  }

  assert {
    condition     = keys(output.service_account_annotations["ai-service"]) == ["iam.gke.io/gcp-service-account"]
    error_message = "GKE service accounts are linked by the iam.gke.io annotation."
  }
}

run "gpu_pool_on_request" {
  command = apply

  variables {
    gpu_pool = { enabled = true }
  }

  assert {
    condition     = length(google_container_node_pool.gpu) == 1 && google_container_node_pool.gpu[0].autoscaling[0].total_min_node_count == 0
    error_message = "The GPU pool must exist when enabled and scale from zero."
  }
}

run "rejects_invalid_name" {
  command = plan

  variables {
    name = "Platform_Dev"
  }

  expect_failures = [var.name]
}
