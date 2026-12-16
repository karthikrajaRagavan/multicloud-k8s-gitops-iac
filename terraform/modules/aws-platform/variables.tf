variable "name" {
  description = "Short platform name used as a prefix for every resource, for example platform-dev."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,18}[a-z0-9]$", var.name))
    error_message = "name must be 4-20 characters: lowercase letters, digits and hyphens."
  }
}

variable "vpc_cidr" {
  description = "Address range of the VPC. Public and private subnets are carved from it."
  type        = string
  default     = "10.30.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid CIDR block."
  }
}

variable "az_count" {
  description = "Number of availability zones to spread subnets and nodes across."
  type        = number
  default     = 3

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3."
  }
}

variable "single_nat_gateway" {
  description = "One NAT gateway for all zones (cheaper) instead of one per zone (survives a zone outage)."
  type        = bool
  default     = true
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version. null uses the current EKS default."
  type        = string
  default     = null
}

variable "endpoint_public_access" {
  description = "Expose the cluster API endpoint publicly, limited to public_access_cidrs."
  type        = bool
  default     = false
}

variable "public_access_cidrs" {
  description = "Networks allowed to reach the public API endpoint when it is enabled."
  type        = list(string)
  default     = []

  validation {
    condition     = !var.endpoint_public_access || length(var.public_access_cidrs) > 0
    error_message = "Set public_access_cidrs when endpoint_public_access is true; never open the API to 0.0.0.0/0 by default."
  }
}

variable "general_pool" {
  description = "General managed node group for stateless services."
  type = object({
    instance_types = optional(list(string), ["m6i.large"])
    min_nodes      = optional(number, 1)
    desired_nodes  = optional(number, 2)
    max_nodes      = optional(number, 5)
  })
  default = {}

  validation {
    condition     = var.general_pool.min_nodes <= var.general_pool.desired_nodes && var.general_pool.desired_nodes <= var.general_pool.max_nodes
    error_message = "general_pool needs min_nodes <= desired_nodes <= max_nodes."
  }
}

variable "gpu_pool" {
  description = "Optional GPU node group for model serving. It starts at zero nodes."
  type = object({
    enabled        = optional(bool, false)
    instance_types = optional(list(string), ["g6.xlarge"])
    max_nodes      = optional(number, 2)
  })
  default = {}
}

variable "workloads" {
  description = "Kubernetes workloads that get their own IAM role through EKS Pod Identity. The key is a short workload name."
  type = map(object({
    namespace       = string
    service_account = string
    policy_arns     = optional(list(string), [])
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

variable "repositories" {
  description = "ECR repositories to create, one per image."
  type        = list(string)
  default     = ["ai-service"]
}

variable "secret_names" {
  description = "Secrets Manager secrets to create, without values. Values are added outside Terraform so they never reach the state file."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags applied to every resource."
  type        = map(string)
  default     = {}
}
