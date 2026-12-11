provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "egress-only" {
  cidr_block       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support   = true
  enable_dns_hostnames = true

  egress_only_gateway {
    vpc_peering_connection_id = aws_vpc_peering_connection.peer.id
  }
}

resource "aws_vpc_peering_connection" "peer" {
  peer_vpc_id   = aws_vpc.main.id
  vpc_id        = aws_vpc.egress-only.id
  peer_region   = "us-west-2"
  auto_accept   = true
  tags = {
    Name = "Egress Only Peering connection"
  }
}

resource "aws_vpc_egress_only_internet_gateway" "egress_only_gateway" {
  vpc_id = aws_vpc.egress-only.id
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}
