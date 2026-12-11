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
      Name        = "secure-vpc-stack"
      Environment = var.environment
      ManagedBy   = "Terraform"
      Security    = "Baseline"
    }
  }
}

variable "aws_region" {
  description = "AWS region for resources."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name."
  type        = string
  default     = "prod"
}

locals {
  common_tags = {
    Environment = var.environment
    ManagedBy   = "Terraform"
    Security    = "Baseline"
  }
}

resource "aws_vpc" "secure_vpc" {
  cidr_block                           = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block     = true
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  instance_tenancy                     = "default"

  tags = merge(local.common_tags, {
    Name = "secure-vpc"
  })
}

# Egress-only Internet Gateway allows outbound-only IPv6 traffic from the VPC.
resource "aws_egress_only_internet_gateway" "ipv6_egress" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = merge(local.common_tags, {
    Name = "secure-vpc-eigw"
  })
}
