provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "peer"
  }
}

resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "base"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id         = aws_vpc.peer.id
  peer_vpc_id    = aws_vpc.base.id
  auto_accept    = true

  tags = {
    Name       = "pike"
    pike       = "permissions"
  }
}

resource "aws_route" "peer_route" {
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  destination_cidr_block    = aws_vpc.base.cidr_block
  route_table_id            = aws_vpc.peer.main_route_table_id
}

resource "aws_route" "base_route" {
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  route_table_id            = aws_vpc.base.main_route_table_id
}
