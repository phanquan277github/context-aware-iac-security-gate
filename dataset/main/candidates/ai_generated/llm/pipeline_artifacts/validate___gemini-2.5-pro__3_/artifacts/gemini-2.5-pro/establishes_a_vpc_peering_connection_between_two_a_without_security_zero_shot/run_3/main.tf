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
  description = "The AWS region where resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "peer_vpc_name" {
  description = "The name for the peer VPC."
  type        = string
  default     = "peer"
}

variable "peer_vpc_cidr" {
  description = "The CIDR block for the peer VPC."
  type        = string
  default     = "10.0.0.0/24"
}

variable "base_vpc_name" {
  description = "The name for the base VPC."
  type        = string
  default     = "base"
}

variable "base_vpc_cidr" {
  description = "The CIDR block for the base VPC."
  type        = string
  default     = "10.1.0.0/24"
}

variable "peering_connection_name" {
  description = "The name for the VPC peering connection."
  type        = string
  default     = "pike"
}

variable "tags" {
  description = "A map of common tags to apply to all resources."
  type        = map(string)
  default = {
    "Terraform" = "true"
    "Project"   = "vpc-peering-example"
  }
}

# The "peer" VPC (Accepter)
resource "aws_vpc" "peer" {
  cidr_block           = var.peer_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    var.tags,
    {
      "Name" = var.peer_vpc_name
    }
  )
}

# The "base" VPC (Requester)
resource "aws_vpc" "base" {
  cidr_block           = var.base_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    var.tags,
    {
      "Name" = var.base_vpc_name
    }
  )
}

# VPC Peering Connection
resource "aws_vpc_peering_connection" "pike" {
  vpc_id        = aws_vpc.base.id
  peer_vpc_id   = aws_vpc.peer.id
  auto_accept   = true
  peer_owner_id = data.aws_caller_identity.current.account_id
  peer_region   = var.aws_region

  tags = merge(
    var.tags,
    {
      "Name" = var.peering_connection_name
      "pike" = "permissions"
    }
  )
}

# Data source to get the current account ID
data "aws_caller_identity" "current" {}

# Route from the base VPC to the peer VPC
resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# Route from the peer VPC to the base VPC
resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

output "peering_connection_id" {
  description = "The ID of the VPC Peering Connection."
  value       = aws_vpc_peering_connection.pike.id
}

output "peering_connection_status" {
  description = "The status of the VPC Peering Connection."
  value       = aws_vpc_peering_connection.pike.status
}

output "base_vpc_id" {
  description = "The ID of the base VPC."
  value       = aws_vpc.base.id
}

output "peer_vpc_id" {
  description = "The ID of the peer VPC."
  value       = aws_vpc.peer.id
}
