provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id

  subnet_ids = [aws_subnet.example.id]

  ingress {
    protocol    = "tcp"
    rule_no     = 100
    action      = "allow"
    cidr_block = "0.0.0.0/0"
    from_port   = 22
    to_port     = 22
  }

  egress {
    protocol    = "-1"
    rule_no     = 100
    action      = "allow"
    cidr_block = "0.0.0.0/0"
    from_port   = 0
    to_port     = 0
  }
}
