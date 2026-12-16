variable "project_id" {
  description = "Google Cloud project that holds the platform."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be a valid Google Cloud project ID."
  }
}

variable "region" {
  description = "Region for the network, the regional cluster and the registry."
  type        = string
  default     = "us-central1"
}

variable "name" {
  description = "Short platform name used as a prefix for every resource, for example platform-dev."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,18}[a-z0-9]$", var.name))
    error_message = "name must be 4-20 characters: lowercase letters, digits and hyphens."
  }
}

variable "network_cidrs" {
  description = "Address ranges: node subnet, pod and service secondary ranges, and the control plane range."
  type = object({
    nodes    = string
    pods     = string
    services = string
    master   = string
  })
  default = {
    nodes    = "10.10.0.0/20"
    pods     = "10.20.0.0/14"
    services = "10.24.0.0/20"
    master   = "172.16.0.0/28"
  }

  validation {
    condition     = alltrue([for c in values(var.network_cidrs) : can(cidrhost(c, 0))])
    error_message = "Every entry in network_cidrs must be a valid CIDR block."
  }
}

variable "release_channel" {
  description = "GKE release channel. The channel picks the Kubernetes version and upgrades it."
  type        = string
  default     = "REGULAR"

  validation {
    condition     = contains(["RAPID", "REGULAR", "STABLE"], var.release_channel)
    error_message = "release_channel must be RAPID, REGULAR or STABLE."
  }
}

variable "private_endpoint" {
  description = "If true, the control plane has no public endpoint and is reachable only from inside the VPC."
  type        = bool
  default     = false
}

variable "master_authorized_cidrs" {
  description = "Networks allowed to reach the control plane endpoint."
  type = list(object({
    cidr = string
    name = string
  }))
  default = []
}

variable "general_pool" {
  description = "General node pool for stateless services. Counts are totals across the region's zones."
  type = object({
    machine_type = optional(string, "e2-standard-4")
    min_nodes    = optional(number, 1)
    max_nodes    = optional(number, 5)
  })
  default = {}

  validation {
    condition     = var.general_pool.min_nodes >= 0 && var.general_pool.max_nodes >= var.general_pool.min_nodes
    error_message = "general_pool needs 0 <= min_nodes <= max_nodes."
  }
}

variable "gpu_pool" {
  description = "Optional GPU node pool for model serving. It scales from zero, so it costs nothing until a GPU pod is scheduled."
  type = object({
    enabled           = optional(bool, false)
    machine_type      = optional(string, "g2-standard-8")
    accelerator_type  = optional(string, "nvidia-l4")
    accelerator_count = optional(number, 1)
    max_nodes         = optional(number, 2)
    zones             = optional(list(string), [])
  })
  default = {}
}

variable "workloads" {
  description = "Kubernetes workloads that get their own Google service account through Workload Identity. The key is a short workload name."
  type = map(object({
    namespace       = string
    service_account = string
    project_roles   = optional(list(string), [])
  }))
  default = {}
}

variable "external_secrets" {
  description = "Namespace and service account of the External Secrets Operator controller."
  type = object({
    namespace       = optional(string, "external-secrets")
    service_account = optional(string, "external-secrets")
  })
  default = {}
}

variable "secret_names" {
  description = "Secret Manager secrets to create, without values. Values are added outside Terraform so they never reach the state file."
  type        = list(string)
  default     = []
}

variable "deletion_protection" {
  description = "Protect the cluster from terraform destroy. Keep true for production."
  type        = bool
  default     = true
}

variable "labels" {
  description = "Labels applied to every resource that supports them."
  type        = map(string)
  default     = {}
}
