provider "aws" {
  region = "us-west-2"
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
  vpc_id         = aws_vpc.peer.id
  peer_vpc_id    = aws_vpc.base.id
  auto_accept    = true

  tags = {
    pike = "permissions"
  }
}

resource "aws_route" "route_to_peer" {
  route_table_id         = aws_vpc.base.main_route_table_id
  destination_cidr_block = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "route_to_base" {
  route_table_id         = aws_vpc.peer.main_route_table_id
  destination_cidr_block = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
