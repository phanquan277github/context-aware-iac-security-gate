provider "aws" {
  region = "us-west-2"
  version = "~> 4.0"
}

# VPC "peer"
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "peer"
  }
}

# VPC "base"
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "base"
  }
}

# Peering connection "pike"
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  tags = {
    pike = "permissions"
  }
}

# Accept the peering connection in the base VPC
resource "aws_vpc_peering_connection_accepter" "accepter" {
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  auto_accept               = true

  tags = {
    Name = "accepter"
  }
}

# Security group in the "peer" VPC to allow communication with the "base" VPC
resource "aws_security_group" "peer_sg" {
  vpc_id = aws_vpc.peer.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.base.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "peer_sg"
  }
}

# Security group in the "base" VPC to allow communication with the "peer" VPC
resource "aws_security_group" "base_sg" {
  vpc_id = aws_vpc.base.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.peer.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "base_sg"
  }
}
