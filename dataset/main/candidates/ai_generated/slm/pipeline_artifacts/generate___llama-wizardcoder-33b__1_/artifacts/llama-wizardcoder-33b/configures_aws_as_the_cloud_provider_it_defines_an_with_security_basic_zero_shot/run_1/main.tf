provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block       = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support = true
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id

  ingress {
    protocol    = "tcp"
    rule_no     = 100
    from_port   = 80
    to_port     = 80
    cidr_block = "10.3.0.0/18"
    action     = "allow"
  }

  egress {
    protocol    = "tcp"
    rule_no     = 100
    from_port   = 443
    to_port     = 443
    cidr_block = "10.3.0.0/18"
    action     = "allow"
  }

  tags = {
    Name = "example-acl"
  }
}
