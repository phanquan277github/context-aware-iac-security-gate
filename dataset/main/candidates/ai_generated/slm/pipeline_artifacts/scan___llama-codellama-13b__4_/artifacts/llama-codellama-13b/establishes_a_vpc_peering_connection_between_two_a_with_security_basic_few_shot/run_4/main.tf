provider "aws" {
  region = "us-east-2"
}

# Configure the VPC peering connection
resource "aws_vpc_peering_connection" "peering" {
  vpc_id      = aws_vpc.base.id
  peer_vpc_id = aws_vpc.peer.id
  peer_region = "us-east-2"
  tags = {
    pike = "permissions"
  }
}

# Configure the base VPC
resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/24"
  tags = {
    Name = "base"
  }
}

# Configure the peer VPC
resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/24"
  tags = {
    Name = "peer"
  }
}
