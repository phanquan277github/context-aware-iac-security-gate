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
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "vpc_peer_name" {
  description = "Name for the peer VPC"
  type        = string
  default     = "peer"
}

variable "vpc_peer_cidr_block" {
  description = "CIDR block for the peer VPC"
  type        = string
  default     = "10.0.0.0/24"
}

variable "vpc_base_name" {
  description = "Name for the base VPC"
  type        = string
  default     = "base"
}

variable "vpc_base_cidr_block" {
  description = "CIDR block for the base VPC"
  type        = string
  default     = "10.1.0.0/24"
}

variable "vpc_peering_name" {
  description = "Name for the VPC peering connection"
  type        = string
  default     = "pike"
}

resource "aws_vpc" "peer" {
  cidr_block = var.vpc_peer_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = var.vpc_peer_name
  }
}

resource "aws_vpc" "base" {
  cidr_block = var.vpc_base_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = var.vpc_base_name
  }
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id

  auto_accept = true

  tags = {
    Name = var.vpc_peering_name
    pike = "permissions"
  }
}

output "peer_vpc_id" {
  description = "ID of the peer VPC"
  value       = aws_vpc.peer.id
}

output "base_vpc_id" {
  description = "ID of the base VPC"
  value       = aws_vpc.base.id
}

output "peering_connection_id" {
  description = "ID of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.id
}
