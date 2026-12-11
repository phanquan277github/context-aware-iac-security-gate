provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = {
    Name = "example"
  }
}

resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
  tags = {
    Name = "example"
  }
}

resource "aws_network_acl" "example" {
  vpc_id     = aws_vpc.example.id
  subnet_id  = aws_subnet.example.id
  egress {
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    protocol   = "-1"
    rule_no    = 1
    to_port    = 0
  }
  egress {
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    protocol   = "tcp"
    rule_no    = 2
    to_port    = 80
  }
  egress {
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    protocol   = "tcp"
    rule_no    = 3
    to_port    = 443
  }
  ingress {
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    protocol   = "-1"
    rule_no    = 1
    to_port    = 0
  }
  ingress {
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    protocol   = "tcp"
    rule_no    = 2
    to_port    = 80
  }
  ingress {
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    protocol   = "tcp"
    rule_no    = 3
    to_port    = 443
  }
  tags = {
    Name = "example"
  }
}
