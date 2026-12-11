provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example_vpc" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_network_acl" "example_nacl" {
  vpc_id = aws_vpc.example_vpc.id

  ingress {
    rule_no     = 100
    protocol   = "tcp"
    from_port  = 80
    to_port    = 80
    cidr_block = "10.3.0.0/18"
    action     = "allow"
  }

  egress {
    rule_no     = 100
    protocol   = "tcp"
    from_port  = 443
    to_port    = 443
    cidr_block = "10.3.0.0/18"
    action     = "allow"
  }

  tags = {
    Name = "example-nacl"
  }
}
