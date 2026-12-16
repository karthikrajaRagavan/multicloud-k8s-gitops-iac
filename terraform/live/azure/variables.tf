variable "subscription_id" {
  description = "Azure subscription for this environment."
  type        = string
}

variable "location" {
  description = "Azure region for the platform."
  type        = string
  default     = "eastus"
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

variable "private_cluster" {
  description = "Private API server endpoint only."
  type        = bool
  default     = true
}

variable "api_server_authorized_ip_ranges" {
  description = "Networks allowed to reach a public API server."
  type        = list(string)
  default     = []
}

variable "general_pool" {
  description = "General node pool settings. Unset fields use the module defaults."
  type = object({
    vm_size   = optional(string)
    min_nodes = optional(number)
    max_nodes = optional(number)
  })
  default = {}
}

variable "gpu_pool" {
  description = "GPU node pool settings. Unset fields use the module defaults."
  type = object({
    enabled   = optional(bool)
    vm_size   = optional(string)
    max_nodes = optional(number)
  })
  default = {}
}

variable "workloads" {
  description = "Workloads that get a cloud identity."
  type = map(object({
    namespace        = string
    service_account  = string
    role_definitions = optional(list(string), [])
  }))
  default = {
    ai-service = {
      namespace        = "ai-service"
      service_account  = "ai-service"
      role_definitions = ["Cognitive Services OpenAI User"]
    }
  }
}

variable "key_vault_admin_ip_ranges" {
  description = "Networks allowed to reach Key Vault to add secret values."
  type        = list(string)
  default     = []
}

variable "registry_name" {
  description = "Globally unique container registry name. null derives one from the prefix."
  type        = string
  default     = null
}

variable "key_vault_name" {
  description = "Globally unique Key Vault name. null derives one from the prefix."
  type        = string
  default     = null
}

variable "tags" {
  description = "Extra tags for every resource."
  type        = map(string)
  default     = {}
}
