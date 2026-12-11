terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "vpc-peering"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

variable "aws_region" {
  type        = string
  description = "AWS region for all resources."
  default     = "us-east-1"
}

variable "environment" {
  type        = string
  description = "Deployment environment tag."
  default     = "dev"
}

locals {
  common_tags = {
    Project     = "vpc-peering"
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_vpc" "peer" {
  cidr_block                       = "10.0.0.0/24"
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = false

  tags = merge(local.common_tags, {
    Name = "peer"
  })
}

resource "aws_vpc" "base" {
  cidr_block                       = "10.1.0.0/24"
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = false

  tags = merge(local.common_tags, {
    Name = "base"
  })
}

# Default security groups are locked down to avoid permissive intra-VPC access.
resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  revoke_rules_on_delete = true

  tags = merge(local.common_tags, {
    Name = "peer-default-sg"
  })
}

resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  revoke_rules_on_delete = true

  tags = merge(local.common_tags, {
    Name = "base-default-sg"
  })
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = merge(local.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}
