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
      Project     = "vpc-peering"
      Environment = "prod"
      ManagedBy   = "terraform"
      Security    = "least-privilege"
    }
  }
}

variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-1"
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  common_tags = {
    Project     = "vpc-peering"
    Environment = "prod"
    ManagedBy   = "terraform"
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

# Private subnets only; no public exposure
resource "aws_subnet" "peer_private" {
  vpc_id                  = aws_vpc.peer.id
  cidr_block              = "10.0.0.0/25"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false

  tags = merge(local.common_tags, {
    Name = "peer-private-subnet"
    Tier = "private"
  })
}

resource "aws_subnet" "base_private" {
  vpc_id                  = aws_vpc.base.id
  cidr_block              = "10.1.0.0/25"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false

  tags = merge(local.common_tags, {
    Name = "base-private-subnet"
    Tier = "private"
  })
}

# Dedicated route tables for controlled peering routes
resource "aws_route_table" "peer_private" {
  vpc_id = aws_vpc.peer.id

  tags = merge(local.common_tags, {
    Name = "peer-private-rt"
  })
}

resource "aws_route_table" "base_private" {
  vpc_id = aws_vpc.base.id

  tags = merge(local.common_tags, {
    Name = "base-private-rt"
  })
}

resource "aws_route_table_association" "peer_private" {
  subnet_id      = aws_subnet.peer_private.id
  route_table_id = aws_route_table.peer_private.id
}

resource "aws_route_table_association" "base_private" {
  subnet_id      = aws_subnet.base_private.id
  route_table_id = aws_route_table.base_private.id
}

# Security-first VPC peering with explicit acceptance in same account/region
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  tags = merge(local.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}

# Routes to allow communication between VPCs over the peering connection
resource "aws_route" "peer_to_base" {
  route_table_id            = aws_route_table.peer_private.id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "base_to_peer" {
  route_table_id            = aws_route_table.base_private.id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
