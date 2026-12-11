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
  description = "AWS region for all resources."
  type        = string
  default     = "us-east-1"
}

# The first VPC, which will act as the peer
resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/24"

  tags = {
    Name = "peer"
  }
}

# The second VPC, which will act as the base/requester
resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/24"

  tags = {
    Name = "base"
  }
}

# Create the VPC peering connection request
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.base.id
  peer_vpc_id = aws_vpc.peer.id
  auto_accept = true # Automatically accept the peering request

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

# Add a route from the base VPC to the peer VPC
resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# Add a route from the peer VPC to the base VPC
resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

output "vpc_peering_connection_id" {
  description = "The ID of the VPC Peering Connection."
  value       = aws_vpc_peering_connection.pike.id
}

output "base_vpc_id" {
  description = "The ID of the base VPC."
  value       = aws_vpc.base.id
}

output "peer_vpc_id" {
  description = "The ID of the peer VPC."
  value       = aws_vpc.peer.id
}
