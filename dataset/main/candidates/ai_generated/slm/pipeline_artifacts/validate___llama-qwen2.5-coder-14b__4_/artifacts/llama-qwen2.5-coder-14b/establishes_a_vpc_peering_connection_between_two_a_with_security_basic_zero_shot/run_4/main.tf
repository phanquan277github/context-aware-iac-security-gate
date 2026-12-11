provider "aws" {
  region = "us-west-2"  # Specify your desired AWS region
}

# VPC 1: "peer"
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "peer"
  }
}

# VPC 2: "base"
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "base"
  }
}

# Peering Connection between VPC "peer" and VPC "base"
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  tags = {
    Name      = "pike"
    pike      = "permissions"
    terraform = "true"
  }
}
