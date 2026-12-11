provider "aws" {
  region     = "us-west-2"
  access_key = "my-access-key"
  secret_key = "my-secret-key"
}

resource "aws_vpc" "base" {
  cidr_block = "10.0.0.0/24"
  tags = {
    Name = "base"
  }
}

resource "aws_vpc" "peer" {
  cidr_block = "10.1.0.0/24"
  tags = {
    Name = "peer"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.base.id
  vpc_id     = aws_vpc.peer.id
  tags = {
    Pike = "permissions"
  }
}
