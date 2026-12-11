provider "aws" {
  region  = "us-west-2"  # change this as per your requirements
}

resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/24"

  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/24"

  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true

  tags = {
    "pike" = "permissions"
  }
}
