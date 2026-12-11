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
  type        = string
  description = "The AWS region to deploy the resources in."
  default     = "us-east-1"
}

variable "peer_vpc_cidr" {
  type        = string
  description = "The CIDR block for the 'peer' VPC."
  default     = "10.0.0.0/24"
}

variable "base_vpc_cidr" {
  type        = string
  description = "The CIDR block for the 'base' VPC."
  default     = "10.1.0.0/24"
}

variable "peering_connection_name" {
  type        = string
  description = "The name for the VPC peering connection."
  default     = "pike"
}

variable "common_tags" {
  type        = map(string)
  description = "Common tags to apply to all resources."
  default = {
    Terraform   = "true"
    Environment = "production"
  }
}

resource "aws_vpc" "peer" {
  cidr_block           = var.peer_vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    var.common_tags,
    {
      Name = "peer"
    }
  )
}

resource "aws_vpc" "base" {
  cidr_block           = var.base_vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    var.common_tags,
    {
      Name = "base"
    }
  )
}

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true

  # The requester VPC (base) can resolve public DNS hostnames to
  # private IP addresses when queried from instances in the accepter VPC (peer).
  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  # The accepter VPC (peer) can resolve public DNS hostnames to
  # private IP addresses when queried from instances in the requester VPC (base).
  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = merge(
    var.common_tags,
    {
      Name = var.peering_connection_name
      pike = "permissions"
    }
  )
}

resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

output "peer_vpc_id" {
  description = "The ID of the 'peer' VPC."
  value       = aws_vpc.peer.id
}

output "base_vpc_id" {
  description = "The ID of the 'base' VPC."
  value       = aws_vpc.base.id
}

output "peering_connection_id" {
  description = "The ID of the VPC peering connection."
  value       = aws_vpc_peering_connection.pike.id
}

output "peering_connection_status" {
  description = "The status of the VPC peering connection."
  value       = aws_vpc_peering_connection.pike.status
}
