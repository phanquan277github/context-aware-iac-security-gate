provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/16"
}

resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_security_group" "sg_base" {
  vpc_id = aws_vpc.base.id
  ingress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["10.0.0.0/16"]
    security_group_id = aws_security_group.sg_peer.id
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "sg_peer" {
  vpc_id = aws_vpc.peer.id
  ingress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["10.1.0.0/16"]
    security_group_id = aws_security_group.sg_base.id
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id         = aws_vpc.base.id
  peer_vpc_id    = aws_vpc.peer.id
  peer_region    = "us-west-2"
  peer_owner_id  = "123456789012"
  auto_accept    = true
  tags = {
    pike = "permissions"
  }
}
