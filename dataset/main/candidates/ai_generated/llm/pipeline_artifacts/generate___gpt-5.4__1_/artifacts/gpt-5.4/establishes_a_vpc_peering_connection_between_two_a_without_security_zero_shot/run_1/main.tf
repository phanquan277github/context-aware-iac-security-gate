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
  description = "AWS region where the VPCs and peering connection will be created."
  type        = string
  default     = "us-east-1"
}

locals {
  common_tags = {
    ManagedBy = "Terraform"
  }
}

resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "peer"
  })
}

resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "base"
  })
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  tags = merge(local.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}

output "peer_vpc_id" {
  description = "ID of the peer VPC."
  value       = aws_vpc.peer.id
}

output "base_vpc_id" {
  description = "ID of the base VPC."
  value       = aws_vpc.base.id
}

output "pike_peering_connection_id" {
  description = "ID of the VPC peering connection."
  value       = aws_vpc_peering_connection.pike.id
}
