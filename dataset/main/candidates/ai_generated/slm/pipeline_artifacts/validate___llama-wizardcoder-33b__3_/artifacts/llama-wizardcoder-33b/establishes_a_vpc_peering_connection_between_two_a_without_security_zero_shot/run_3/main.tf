terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-west-2"
}

variable "peer_vpc_cidr" {
  type        = string
  description = "The CIDR block for the 'peer' VPC."
  default     = "10.0.0.0/24"
}

variable "base_vpc_cidr" {
  type        = string
  description = "The CIDR block for the 'base' VPC."
  default     = "10.1.0.0/24"
}

resource "aws_vpc" "peer" {
  cidr_block = var.peer_vpc_cidr
}

resource "aws_vpc" "base" {
  cidr_block = var.base_vpc_cidr
}

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.base.id
  vpc_id      = aws_vpc.peer.id
  tags = {
    "pike" = "permissions"
  }
}

output "peer_vpc_id" {
  value = aws_vpc.peer.id
}

output "base_vpc_id" {
  value = aws_vpc.base.id
}

output "pike_connection_id" {
  value = aws_vpc_peering_connection.pike.id
}
