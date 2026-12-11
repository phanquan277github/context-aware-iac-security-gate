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
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  ipv6_cidr_block      = cidrsubnet(data.aws_vpc_ipv6_cidr_block.default.ipv6_cidr_block, 8, 0)
  ipv6_ipam_pool_id    = data.aws_vpc_ipv6_cidr_block.default.ipv6_ipam_pool_id
  ipv6_netmask_length  = data.aws_vpc_ipv6_cidr_block.default.ipv6_netmask_length

  tags = {
    Name = "main-vpc"
  }
}

data "aws_vpc_ipv6_cidr_block" "default" {
  vpc_id = aws_vpc.main.id
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_ipv6_cidr_block" {
  description = "IPv6 CIDR block of the VPC"
  value       = aws_vpc.main.ipv6_cidr_block
}
