# Workload Identity: each Kubernetes service account is allowed to act as one Google service
# account. Pods get short-lived tokens from the GKE metadata server; nothing is stored as a key.

locals {
  workloads = merge(var.workloads, {
    external-secrets = {
      namespace       = var.external_secrets.namespace
      service_account = var.external_secrets.service_account
      project_roles   = []
    }
  })

  workload_roles = merge({}, [
    for key, w in local.workloads : {
      for role in w.project_roles : "${key}|${role}" => { workload = key, role = role }
    }
  ]...)
}

resource "google_service_account" "workload" {
  for_each = local.workloads

  project      = var.project_id
  account_id   = substr("${var.name}-${each.key}", 0, 30)
  display_name = "${each.value.namespace}/${each.value.service_account} on ${var.name}"
}

resource "google_service_account_iam_member" "workload_identity" {
  for_each = local.workloads

  service_account_id = google_service_account.workload[each.key].name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.project_id}.svc.id.goog[${each.value.namespace}/${each.value.service_account}]"

  # The identity pool exists only once the cluster has been created.
  depends_on = [google_container_cluster.this]
}

resource "google_project_iam_member" "workload" {
  for_each = local.workload_roles

  project = var.project_id
  role    = each.value.role
  member  = "serviceAccount:${google_service_account.workload[each.value.workload].email}"
}
