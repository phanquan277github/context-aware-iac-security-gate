provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "example-vpc"
  }
}

resource "aws_subnet" "example" {
  vpc_id            = aws_vpc.example.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"

  tags = {
    Name = "example-subnet"
  }
}

resource "aws_network_acl" "example_ingress" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "example-ingress-nacl"
  }
}

resource "aws_network_acl_rule" "example_ingress_allow_ssh" {
  network_acl_id = aws_network_acl.example_ingress.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  from_port      = 22
  to_port        = 22
  action         = "allow"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_rule" "example_ingress_allow_http" {
  network_acl_id = aws_network_acl.example_ingress.id
  rule_number    = 200
  egress         = false
  protocol       = "tcp"
  from_port      = 80
  to_port        = 80
  action         = "allow"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl" "example_egress" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "example-egress-nacl"
  }
}

resource "aws_network_acl_rule" "example_egress_allow_ssh" {
  network_acl_id = aws_network_acl.example_egress.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  from_port      = 22
  to_port        = 22
  action         = "allow"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_rule" "example_egress_allow_http" {
  network_acl_id = aws_network_acl.example_egress.id
  rule_number    = 200
  egress         = true
  protocol       = "tcp"
  from_port      = 80
  to_port        = 80
  action         = "allow"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_association" "example_subnet_ingress" {
  network_acl_id = aws_network_acl.example_ingress.id
  subnet_id      = aws_subnet.example.id
}

resource "aws_network_acl_association" "example_subnet_egress" {
  network_acl_id = aws_network_acl.example_egress.id
  subnet_id      = aws_subnet.example.id
}
