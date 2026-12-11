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

variable "base_vpc_id" {
  description = "ID of base VPC"
  type        = string
}

variable "peer_vpc_id" {
  description = "ID of peer VPC"
  type        = string
}

resource "aws_vpc_peering_connection" "pike" {
  peer_owner_id = data.aws_caller_identity.current.account_id
  peer_vpc_id   = var.peer_vpc_id
  vpc_id        = var.base_vpc_id
  tags = {
    Name = "pike-vpc-peering"
    pike = "permissions"
  }
}

output "peering_id" {
  description = "ID of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.id
}
