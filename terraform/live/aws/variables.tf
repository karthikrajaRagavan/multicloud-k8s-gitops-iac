variable "region" {
  description = "AWS region for the platform."
  type        = string
  default     = "us-east-1"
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

variable "vpc_cidr" {
  description = "Address range of the VPC."
  type        = string
  default     = "10.30.0.0/16"
}

variable "endpoint_public_access" {
  description = "Expose the cluster API publicly, limited to public_access_cidrs."
  type        = bool
  default     = false
}

variable "public_access_cidrs" {
  description = "Networks allowed to reach the public cluster API."
  type        = list(string)
  default     = []
}

variable "general_pool" {
  description = "General node group settings. Unset fields use the module defaults."
  type = object({
    instance_types = optional(list(string))
    min_nodes      = optional(number)
    desired_nodes  = optional(number)
    max_nodes      = optional(number)
  })
  default = {}
}

variable "gpu_pool" {
  description = "GPU node group settings. Unset fields use the module defaults."
  type = object({
    enabled        = optional(bool)
    instance_types = optional(list(string))
    max_nodes      = optional(number)
  })
  default = {}
}

variable "workloads" {
  description = "Workloads that get a cloud identity. Attach least-privilege policies through policy_arns."
  type = map(object({
    namespace       = string
    service_account = string
    policy_arns     = optional(list(string), [])
  }))
  default = {
    ai-service = {
      namespace       = "ai-service"
      service_account = "ai-service"
    }
  }
}

variable "secret_names" {
  description = "Secrets to create in Secrets Manager (empty, values added outside Terraform)."
  type        = list(string)
  default     = ["ai-service-api-key"]
}

variable "tags" {
  description = "Extra tags for every resource."
  type        = map(string)
  default     = {}
}
