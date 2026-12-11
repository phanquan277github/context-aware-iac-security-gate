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
  vpc_id               = aws_vpc.example.id
  cidr_block           = "10.0.1.0/24"
  availability_zone    = "us-west-2a"
  map_public_ip_on_launch = false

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

resource "aws_network_acl_rule" "example_ingress_allow_all" {
  network_acl_id = aws_network_acl.example_ingress.id
  rule_number    = 100
  egress         = false
  protocol       = "-1"
  action         = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}

resource "aws_network_acl" "example_egress" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "example-egress-nacl"
  }
}

resource "aws_network_acl_rule" "example_egress_allow_all" {
  network_acl_id = aws_network_acl.example_egress.id
  rule_number    = 100
  egress         = true
  protocol       = "-1"
  action         = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}

resource "aws_subnet_network_acl_association" "example_ingress" {
  subnet_id      = aws_subnet.example.id
  network_acl_id = aws_network_acl.example_ingress.id
}

resource "aws_subnet_network_acl_association" "example_egress" {
  subnet_id      = aws_subnet.example.id
  network_acl_id = aws_network_acl.example_egress.id
}
