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
  region = "us-west-2"
}

variable "vpc_peer_cidr_block" {
  type        = string
  description = "CIDR block for the peer VPC"
  default     = "10.0.0.0/24"
}

variable "vpc_base_cidr_block" {
  type        = string
  description = "CIDR block for the base VPC"
  default     = "10.1.0.0/24"
}

variable "vpc_peer_name" {
  type        = string
  description = "Name for the peer VPC"
  default     = "peer"
}

variable "vpc_base_name" {
  type        = string
  description = "Name for the base VPC"
  default     = "base"
}

variable "peering_connection_name" {
  type        = string
  description = "Name for the VPC peering connection"
  default     = "pike"
}

resource "aws_vpc" "peer_vpc" {
  cidr_block           = var.vpc_peer_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = var.vpc_peer_name
  }
}

resource "aws_vpc" "base_vpc" {
  cidr_block           = var.vpc_base_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = var.vpc_base_name
  }
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer_vpc.id
  peer_vpc_id = aws_vpc.base_vpc.id
  auto_accept = true

  tags = {
    pike = "permissions"
  }
}

resource "aws_route" "peer_to_base" {
  route_table_id         = aws_vpc.peer_vpc.main_route_table_id
  destination_cidr_block = var.vpc_base_cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "base_to_peer" {
  route_table_id         = aws_vpc.base_vpc.main_route_table_id
  destination_cidr_block = var.vpc_peer_cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

output "peer_vpc_id" {
  description = "ID of the peer VPC"
  value       = aws_vpc.peer_vpc.id
}

output "base_vpc_id" {
  description = "ID of the base VPC"
  value       = aws_vpc.base_vpc.id
}

output "peering_connection_id" {
  description = "ID of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.id
}
