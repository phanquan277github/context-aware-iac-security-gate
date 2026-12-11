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
  region = "us-east-1"
}

variable "peer_vpc_cidr" {
  type        = string
  description = "The CIDR block for the peer VPC"
  default     = "10.0.0.0/24"
}

variable "base_vpc_cidr" {
  type        = string
  description = "The CIDR block for the base VPC"
  default     = "10.1.0.0/24"
}

resource "aws_vpc" "peer" {
  cidr_block = var.peer_vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support = true

  tags = {
    Name = "peer"
  }
}

resource "aws_vpc" "base" {
  cidr_block = var.base_vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support = true

  tags = {
    Name = "base"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true

  tags = {
    pike = "permissions"
  }
}

output "pike_id" {
  value = aws_vpc_peering_connection.pike.id
  description = "The ID of the VPC peering connection"
}
