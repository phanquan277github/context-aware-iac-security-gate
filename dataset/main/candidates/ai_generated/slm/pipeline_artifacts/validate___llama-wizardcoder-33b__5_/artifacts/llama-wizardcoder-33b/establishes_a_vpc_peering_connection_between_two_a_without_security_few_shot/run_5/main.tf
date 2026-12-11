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

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-west-2"
}

resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/24"

  tags = {
    Name = "peer-vpc"
  }
}

resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/24"

  tags = {
    Name = "base-vpc"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.base.id
  vpc_id      = aws_vpc.peer.id

  tags = {
    Name   = "pike-connection"
    pike   = "permissions"
  }
}

output "vpc_peer_connection_id" {
  description = "ID of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.id
}
