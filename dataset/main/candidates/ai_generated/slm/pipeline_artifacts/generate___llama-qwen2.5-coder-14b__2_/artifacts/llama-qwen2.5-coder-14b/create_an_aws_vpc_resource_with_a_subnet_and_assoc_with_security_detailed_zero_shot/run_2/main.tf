provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "ExampleVPC"
  }
}

resource "aws_subnet" "example" {
  vpc_id            = aws_vpc.example.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a"

  tags = {
    Name = "ExampleSubnet"
  }
}

resource "aws_network_acl" "example_ingress" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "ExampleIngressNACL"
  }
}

resource "aws_network_acl_rule" "example_ingress_allow_http" {
  network_acl_id = aws_network_acl.example_ingress.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  from_port      = 80
  to_port        = 80
  action         = "allow"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_rule" "example_ingress_allow_https" {
  network_acl_id = aws_network_acl.example_ingress.id
  rule_number    = 101
  egress         = false
  protocol       = "tcp"
  from_port      = 443
  to_port        = 443
  action         = "allow"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl" "example_egress" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "ExampleEgressNACL"
  }
}

resource "aws_network_acl_rule" "example_egress_allow_all" {
  network_acl_id = aws_network_acl.example_egress.id
  rule_number    = 100
  egress         = true
  protocol       = "-1"
  from_port      = 0
  to_port        = 0
  action         = "allow"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_association" "ingress" {
  network_acl_id = aws_network_acl.example_ingress.id
  subnet_id      = aws_subnet.example.id
}

resource "aws_network_acl_association" "egress" {
  network_acl_id = aws_network_acl.example_egress.id
  subnet_id      = aws_subnet.example.id
}
