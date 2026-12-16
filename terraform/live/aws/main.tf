terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

locals {
  name = "${var.prefix}-${var.environment}"
  tags = merge(var.tags, {
    platform    = var.prefix
    environment = var.environment
    managed-by  = "terraform"
  })
}

provider "aws" {
  region = var.region

  default_tags {
    tags = local.tags
  }
}

module "platform" {
  source = "../../modules/aws-platform"

  name                   = local.name
  vpc_cidr               = var.vpc_cidr
  single_nat_gateway     = var.environment != "prod"
  endpoint_public_access = var.endpoint_public_access
  public_access_cidrs    = var.public_access_cidrs
  general_pool           = var.general_pool
  gpu_pool               = var.gpu_pool
  workloads              = var.workloads
  secret_names           = var.secret_names
}
