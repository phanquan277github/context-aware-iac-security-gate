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
  description = "AWS region for resource deployment"
  type        = string
  default     = "us-east-1"
}

variable "peer_vpc_cidr" {
  description = "CIDR block for the peer VPC"
  type        = string
  default     = "10.0.0.0/24"
}

variable "base_vpc_cidr" {
  description = "CIDR block for the base VPC"
  type        = string
  default     = "10.1.0.0/24"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

resource "aws_vpc" "peer" {
  cidr_block           = var.peer_vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(var.common_tags, {
    Name = "peer"
  })
}

resource "aws_vpc" "base" {
  cidr_block           = var.base_vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(var.common_tags, {
    Name = "base"
  })
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  tags = merge(var.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}

output "peer_vpc_id" {
  description = "ID of the peer VPC"
  value       = aws_vpc.peer.id
}

output "base_vpc_id" {
  description = "ID of the base VPC"
  value       = aws_vpc.base.id
}

output "vpc_peering_connection_id" {
  description = "ID of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.id
}

output "vpc_peering_connection_status" {
  description = "Status of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.accept_status
}
