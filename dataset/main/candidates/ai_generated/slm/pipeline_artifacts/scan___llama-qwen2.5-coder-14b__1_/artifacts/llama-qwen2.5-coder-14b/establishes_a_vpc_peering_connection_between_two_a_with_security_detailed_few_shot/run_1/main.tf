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
  vpc_id         = aws_vpc.peer.id
  peer_vpc_id    = aws_vpc.base.id
  auto_accept    = true
  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

resource "aws_route" "peer_to_base" {
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  destination_cidr_block    = aws_vpc.base.cidr_block
  route_table_id            = aws_vpc.peer.main_route_table_id
}

resource "aws_route" "base_to_peer" {
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  route_table_id            = aws_vpc.base.main_route_table_id
}
