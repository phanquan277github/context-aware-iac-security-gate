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
  region = "us-west-2"  # You can change this as per your requirements
}

variable "base_vpc_cidr" {
  type        = string
  default     = "10.1.0.0/24"
  description = "Base VPC CIDR block"
}

variable "peer_vpc_cidr" {
  type        = string
  default     = "10.0.0.0/24"
  description = "Peer VPC CIDR block"
}

resource "aws_vpc" "base" {
  cidr_block = var.base_vpc_cidr

  tags = {
    Name = "base"
  }
}

resource "aws_vpc" "peer" {
  cidr_block = var.peer_vpc_cidr

  tags = {
    Name = "peer"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id

  tags = {
    pike = "permissions"
  }
}

output "peer_vpc_id" {
  value = aws_vpc.peer.id
}

output "base_vpc_id" {
  value = aws_vpc.base.id
}

output "vpc_peering_connection_id" {
  value = aws_vpc_peering_connection.pike.id
}
