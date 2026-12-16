variable "name" {
  description = "Short platform name used as a prefix for every resource, for example platform-dev."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,18}[a-z0-9]$", var.name))
    error_message = "name must be 4-20 characters: lowercase letters, digits and hyphens."
  }
}

variable "location" {
  description = "Azure region for every resource."
  type        = string
  default     = "eastus"
}

variable "network_cidrs" {
  description = "Address ranges: the VNet, the node subnet, and the overlay pod and service ranges."
  type = object({
    vnet     = string
    nodes    = string
    pods     = string
    services = string
  })
  default = {
    vnet     = "10.40.0.0/16"
    nodes    = "10.40.0.0/20"
    pods     = "192.168.0.0/16"
    services = "10.41.0.0/16"
  }

  validation {
    condition     = alltrue([for c in values(var.network_cidrs) : can(cidrhost(c, 0))])
    error_message = "Every entry in network_cidrs must be a valid CIDR block."
  }
}

variable "kubernetes_version" {
  description = "AKS Kubernetes version. null uses the current AKS default."
  type        = string
  default     = null
}

variable "sku_tier" {
  description = "AKS control plane tier. Standard adds an uptime SLA; Free suits experiments."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Free", "Standard", "Premium"], var.sku_tier)
    error_message = "sku_tier must be Free, Standard or Premium."
  }
}

variable "private_cluster" {
  description = "If true, the API server has only a private endpoint inside the VNet."
  type        = bool
  default     = true
}

variable "api_server_authorized_ip_ranges" {
  description = "Networks allowed to reach a public API server. Ignored for a private cluster."
  type        = list(string)
  default     = []
}

variable "system_pool" {
  description = "System node pool for cluster add-ons only."
  type = object({
    vm_size   = optional(string, "Standard_D2s_v5")
    min_nodes = optional(number, 2)
    max_nodes = optional(number, 3)
  })
  default = {}
}

variable "general_pool" {
  description = "General node pool for stateless services."
  type = object({
    vm_size   = optional(string, "Standard_D4s_v5")
    min_nodes = optional(number, 1)
    max_nodes = optional(number, 5)
  })
  default = {}

  validation {
    condition     = var.general_pool.min_nodes >= 0 && var.general_pool.max_nodes >= var.general_pool.min_nodes
    error_message = "general_pool needs 0 <= min_nodes <= max_nodes."
  }
}

variable "gpu_pool" {
  description = "Optional GPU node pool for model serving. It scales from zero."
  type = object({
    enabled   = optional(bool, false)
    vm_size   = optional(string, "Standard_NC4as_T4_v3")
    max_nodes = optional(number, 2)
  })
  default = {}
}

variable "workloads" {
  description = "Kubernetes workloads that get their own managed identity through Workload Identity. The key is a short workload name."
  type = map(object({
    namespace        = string
    service_account  = string
    role_definitions = optional(list(string), [])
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

variable "registry_name" {
  description = "Globally unique container registry name (alphanumeric). Defaults to the platform name without hyphens plus a suffix."
  type        = string
  default     = null
}

variable "key_vault_name" {
  description = "Globally unique Key Vault name (3-24 characters). Defaults to the platform name plus -kv."
  type        = string
  default     = null
}

variable "key_vault_admin_ip_ranges" {
  description = "Networks allowed to reach Key Vault besides the cluster, for people who add secret values."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags applied to every resource."
  type        = map(string)
  default     = {}
}
