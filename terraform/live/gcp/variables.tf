variable "project_id" {
  description = "Google Cloud project for this environment."
  type        = string
}

variable "region" {
  description = "Region for the platform."
  type        = string
  default     = "us-central1"
}

variable "prefix" {
  description = "Platform prefix. The environment is appended, for example platform-dev."
  type        = string
  default     = "platform"
}

variable "environment" {
  description = "Environment name."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "master_authorized_cidrs" {
  description = "Networks allowed to reach the cluster API."
  type = list(object({
    cidr = string
    name = string
  }))
  default = []
}

variable "general_pool" {
  description = "General node pool settings. Unset fields use the module defaults."
  type = object({
    machine_type = optional(string)
    min_nodes    = optional(number)
    max_nodes    = optional(number)
  })
  default = {}
}

variable "gpu_pool" {
  description = "GPU node pool settings. Unset fields use the module defaults."
  type = object({
    enabled           = optional(bool)
    machine_type      = optional(string)
    accelerator_type  = optional(string)
    accelerator_count = optional(number)
    max_nodes         = optional(number)
    zones             = optional(list(string))
  })
  default = {}
}

variable "workloads" {
  description = "Workloads that get a cloud identity."
  type = map(object({
    namespace       = string
    service_account = string
    project_roles   = optional(list(string), [])
  }))
  default = {
    ai-service = {
      namespace       = "ai-service"
      service_account = "ai-service"
      project_roles   = ["roles/aiplatform.user"]
    }
  }
}

variable "secret_names" {
  description = "Secrets to create in Secret Manager (empty, values added outside Terraform)."
  type        = list(string)
  default     = ["ai-service-api-key"]
}

variable "labels" {
  description = "Extra labels for every resource."
  type        = map(string)
  default     = {}
}
