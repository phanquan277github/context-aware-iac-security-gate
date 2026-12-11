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
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-1"
}

# The first VPC, which will act as the requester in the peering connection.
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "base"
  }
}

# The second VPC, which will act as the accepter in the peering connection.
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "peer"
  }
}

# Establish the VPC peering connection between the two VPCs.
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.base.id
  peer_vpc_id = aws_vpc.peer.id
  auto_accept = true # Automatically accept the peering connection as both VPCs are in the same account.

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

# Add a route to the main route table of the 'base' VPC to route traffic
# destined for the 'peer' VPC through the peering connection.
resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# Add a route to the main route table of the 'peer' VPC to route traffic
# destined for the 'base' VPC through the peering connection.
resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

output "base_vpc_id" {
  description = "The ID of the base VPC."
  value       = aws_vpc.base.id
}

output "peer_vpc_id" {
  description = "The ID of the peer VPC."
  value       = aws_vpc.peer.id
}

output "vpc_peering_connection_id" {
  description = "The ID of the VPC Peering Connection."
  value       = aws_vpc_peering_connection.pike.id
}
