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
  region = "us-east-1"
}

resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/24"
  tags = {
    Name = "peer"
  }
}

resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/24"
  tags = {
    Name = "base"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id   = aws_vpc.base.id
  vpc_id        = aws_vpc.peer.id
  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

output "peer_id" {
  value = aws_vpc.peer.id
}

output "base_id" {
  value = aws_vpc.base.id
}

output "pike_id" {
  value = aws_vpc_peering_connection.pike.id
}
