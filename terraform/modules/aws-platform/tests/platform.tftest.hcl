# Offline tests: the AWS provider is mocked, so nothing is created and no credentials are used.
#   terraform init && terraform test
mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::111122223333:role/mock"
    }
  }

  mock_resource "aws_kms_key" {
    defaults = {
      arn = "arn:aws:kms:us-east-1:111122223333:key/00000000-0000-0000-0000-000000000000"
    }
  }

  mock_resource "aws_ecr_repository" {
    defaults = {
      repository_url = "111122223333.dkr.ecr.us-east-1.amazonaws.com/platform-dev/ai-service"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }
}

variables {
  name = "platform-dev"
  workloads = {
    ai-service = {
      namespace       = "ai-service"
      service_account = "ai-service"
    }
  }
}

run "defaults" {
  command = apply

  assert {
    condition     = length(aws_subnet.private) == 3 && length(aws_nat_gateway.this) == 1
    error_message = "Expected three private subnets sharing one NAT gateway."
  }

  assert {
    condition     = aws_eks_cluster.this.vpc_config[0].endpoint_public_access == false
    error_message = "The API endpoint must be private by default."
  }

  assert {
    condition     = aws_eks_pod_identity_association.workload["ai-service"].service_account == "ai-service"
    error_message = "The workload's service account must be associated with its IAM role."
  }

  assert {
    condition     = aws_eks_pod_identity_association.external_secrets.namespace == "external-secrets"
    error_message = "External Secrets Operator must get its own IAM role."
  }

  assert {
    condition     = length(aws_eks_node_group.gpu) == 0
    error_message = "The GPU node group must be off unless asked for."
  }
}

run "nat_gateway_per_zone" {
  command = apply

  variables {
    single_nat_gateway = false
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 3
    error_message = "Expected one NAT gateway per zone."
  }
}

run "public_endpoint_needs_cidrs" {
  command = plan

  variables {
    endpoint_public_access = true
  }

  expect_failures = [var.public_access_cidrs]
}
