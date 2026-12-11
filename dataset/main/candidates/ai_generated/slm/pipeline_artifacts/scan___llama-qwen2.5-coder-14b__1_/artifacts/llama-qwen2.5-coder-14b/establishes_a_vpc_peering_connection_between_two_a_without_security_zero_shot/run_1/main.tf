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
  region = "us-west-2"  # Change to your desired AWS region
}

variable "base_vpc_cidr" {
  type        = string
  description = "CIDR block for the base VPC"
  default     = "10.1.0.0/24"
}

variable "peer_vpc_cidr" {
  type        = string
  description = "CIDR block for the peer VPC"
  default     = "10.0.0.0/24"
}

variable "region" {
  type        = string
  description = "AWS region where the VPCs will be created"
  default     = "us-west-2"
}

resource "aws_vpc" "base_vpc" {
  cidr_block = var.base_vpc_cidr
  tags = {
    Name = "base_vpc"
  }
}

resource "aws_vpc" "peer_vpc" {
  cidr_block = var.peer_vpc_cidr
  tags = {
    Name = "peer_vpc"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.base_vpc.id
  peer_vpc_id = aws_vpc.peer_vpc.id
  auto_accept = true

  tags = {
    Name    = "pike"
    pike    = "permissions"
  }
}

output "base_vpc_id" {
  description = "ID of the base VPC"
  value       = aws_vpc.base_vpc.id
}

output "peer_vpc_id" {
  description = "ID of the peer VPC"
  value       = aws_vpc.peer_vpc.id
}

output "peering_connection_id" {
  description = "ID of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.id
}
