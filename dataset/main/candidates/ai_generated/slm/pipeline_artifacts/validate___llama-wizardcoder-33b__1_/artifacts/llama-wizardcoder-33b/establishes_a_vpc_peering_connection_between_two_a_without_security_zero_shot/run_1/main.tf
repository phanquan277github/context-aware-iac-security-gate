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
  region = "us-west-2"  // Change this to your desired AWS region
}

variable "peer_vpc_cidr" {
  type        = string
  default     = "10.0.0.0/24"
  description = "CIDR block for the VPC to peer"
}

variable "base_vpc_cidr" {
  type        = string
  default     = "10.1.0.0/24"
  description = "CIDR block for the VPC to peer with"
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
  auto_accept = true

  tags = {
    pike = "permissions"
  }
}
