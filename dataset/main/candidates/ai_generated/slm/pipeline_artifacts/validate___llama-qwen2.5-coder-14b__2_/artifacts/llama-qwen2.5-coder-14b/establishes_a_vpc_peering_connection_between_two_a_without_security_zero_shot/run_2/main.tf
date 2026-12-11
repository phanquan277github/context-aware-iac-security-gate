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
  region = "us-west-2"  # Specify your desired AWS region
}

variable "peer_vpc_cidr_block" {
  type        = string
  default     = "10.0.0.0/24"
  description = "The CIDR block for the peer VPC"
}

variable "base_vpc_cidr_block" {
  type        = string
  default     = "10.1.0.0/24"
  description = "The CIDR block for the base VPC"
}

variable "peering_connection_name" {
  type        = string
  default     = "pike"
  description = "The name of the VPC peering connection"
}

resource "aws_vpc" "peer" {
  cidr_block = var.peer_vpc_cidr_block
  tags = {
    Name = "peer"
  }
}

resource "aws_vpc" "base" {
  cidr_block = var.base_vpc_cidr_block
  tags = {
    Name = "base"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id         = aws_vpc.peer.id
  peer_vpc_id    = aws_vpc.base.id
  auto_accept    = true
  tags = {
    Name = var.peering_connection_name
    pike = "permissions"
  }
}

output "peer_vpc_id" {
  description = "The ID of the peer VPC"
  value       = aws_vpc.peer.id
}

output "base_vpc_id" {
  description = "The ID of the base VPC"
  value       = aws_vpc.base.id
}

output "peering_connection_id" {
  description = "The ID of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.id
}
