terraform {
  required_version = ">= 1.10"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}

locals {
  name = "${var.prefix}-${var.environment}"
  labels = merge(var.labels, {
    platform    = var.prefix
    environment = var.environment
    managed-by  = "terraform"
  })
}

provider "google" {
  project        = var.project_id
  region         = var.region
  default_labels = local.labels
}

module "platform" {
  source = "../../modules/gcp-platform"

  project_id              = var.project_id
  region                  = var.region
  name                    = local.name
  release_channel         = var.environment == "prod" ? "STABLE" : "REGULAR"
  master_authorized_cidrs = var.master_authorized_cidrs
  general_pool            = var.general_pool
  gpu_pool                = var.gpu_pool
  workloads               = var.workloads
  secret_names            = var.secret_names
  deletion_protection     = var.environment == "prod"
  labels                  = local.labels
}
