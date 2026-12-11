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
  description = "The AWS region to deploy the resources in."
  type        = string
  default     = "us-east-1"
}

variable "peer_vpc_name" {
  description = "The name for the peer VPC (requester)."
  type        = string
  default     = "peer"
}

variable "peer_vpc_cidr" {
  description = "The CIDR block for the peer VPC."
  type        = string
  default     = "10.0.0.0/24"
}

variable "base_vpc_name" {
  description = "The name for the base VPC (accepter)."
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
  description = "A map of tags to apply to the resources."
  type        = map(string)
  default = {
    pike = "permissions"
  }
}

resource "aws_vpc" "peer" {
  cidr_block           = var.peer_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = var.peer_vpc_name
  }
}

resource "aws_vpc" "base" {
  cidr_block           = var.base_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = var.base_vpc_name
  }
}

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.base.id
  vpc_id      = aws_vpc.peer.id
  auto_accept = true

  tags = merge(
    {
      Name = var.peering_connection_name
    },
    var.tags
  )
}

resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

output "peering_connection_id" {
  description = "The ID of the VPC Peering Connection."
  value       = aws_vpc_peering_connection.pike.id
}

output "peer_vpc_id" {
  description = "The ID of the peer VPC."
  value       = aws_vpc.peer.id
}

output "base_vpc_id" {
  description = "The ID of the base VPC."
  value       = aws_vpc.base.id
}

output "peering_connection_status" {
  description = "The status of the VPC Peering Connection."
  value       = aws_vpc_peering_connection.pike.accept_status
}
