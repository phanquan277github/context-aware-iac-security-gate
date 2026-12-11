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
    tags = merge(
      var.common_tags,
      {
        ManagedBy = "Terraform"
      }
    )
  }
}

variable "aws_region" {
  description = "AWS region for resources."
  type        = string
  default     = "us-east-1"
}

variable "peer_vpc_cidr" {
  description = "CIDR block for the peer VPC."
  type        = string
  default     = "10.0.0.0/24"
}

variable "base_vpc_cidr" {
  description = "CIDR block for the base VPC."
  type        = string
  default     = "10.1.0.0/24"
}

variable "common_tags" {
  description = "Common tags applied to all resources."
  type        = map(string)
  default     = {}
}

resource "aws_vpc" "peer" {
  cidr_block           = var.peer_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    var.common_tags,
    {
      Name = "peer"
    }
  )
}

resource "aws_vpc" "base" {
  cidr_block           = var.base_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    var.common_tags,
    {
      Name = "base"
    }
  )
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  tags = merge(
    var.common_tags,
    {
      Name = "pike"
      pike = "permissions"
    }
  )
}

resource "aws_route_table" "peer" {
  vpc_id = aws_vpc.peer.id

  route {
    cidr_block                = aws_vpc.base.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = merge(
    var.common_tags,
    {
      Name = "peer-rt"
    }
  )
}

resource "aws_route_table" "base" {
  vpc_id = aws_vpc.base.id

  route {
    cidr_block                = aws_vpc.peer.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = merge(
    var.common_tags,
    {
      Name = "base-rt"
    }
  )
}
