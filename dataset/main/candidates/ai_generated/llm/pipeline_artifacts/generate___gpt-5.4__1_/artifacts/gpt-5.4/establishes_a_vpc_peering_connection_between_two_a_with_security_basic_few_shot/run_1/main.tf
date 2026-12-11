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
  description = "Common tags applied to all resources"
  type        = map(string)
  default = {
    ManagedBy = "Terraform"
  }
}

# VPC for peer network with DNS support enabled
resource "aws_vpc" "peer" {
  cidr_block                           = var.peer_vpc_cidr
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  instance_tenancy                     = "default"
  assign_generated_ipv6_cidr_block     = false
  enable_network_address_usage_metrics = true

  tags = merge(
    var.common_tags,
    {
      Name = "peer"
    }
  )
}

# VPC for base network with DNS support enabled
resource "aws_vpc" "base" {
  cidr_block                           = var.base_vpc_cidr
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  instance_tenancy                     = "default"
  assign_generated_ipv6_cidr_block     = false
  enable_network_address_usage_metrics = true

  tags = merge(
    var.common_tags,
    {
      Name = "base"
    }
  )
}

# Route tables for each VPC
resource "aws_route_table" "peer" {
  vpc_id = aws_vpc.peer.id

  tags = merge(
    var.common_tags,
    {
      Name = "peer-rt"
    }
  )
}

resource "aws_route_table" "base" {
  vpc_id = aws_vpc.base.id

  tags = merge(
    var.common_tags,
    {
      Name = "base-rt"
    }
  )
}

# VPC peering connection between peer and base VPCs
resource "aws_vpc_peering_connection" "pike" {
  vpc_id        = aws_vpc.peer.id
  peer_vpc_id   = aws_vpc.base.id
  auto_accept   = true
  peer_region   = var.aws_region

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = merge(
    var.common_tags,
    {
      Name = "pike"
      pike = "permissions"
    }
  )
}

# Routes to enable communication across the peering connection
resource "aws_route" "peer_to_base" {
  route_table_id            = aws_route_table.peer.id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "base_to_peer" {
  route_table_id            = aws_route_table.base.id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
