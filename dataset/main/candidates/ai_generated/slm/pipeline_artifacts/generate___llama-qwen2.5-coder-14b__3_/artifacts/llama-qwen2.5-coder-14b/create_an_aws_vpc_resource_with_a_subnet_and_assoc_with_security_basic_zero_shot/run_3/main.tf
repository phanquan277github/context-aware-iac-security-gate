provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"

  tags = {
    Name = "private-subnet"
  }
}

resource "aws_network_acl" "private_ingress" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "private-ingress-acl"
  }
}

resource "aws_network_acl_rule" "private_ingress_all" {
  network_acl_id = aws_network_acl.private_ingress.id
  rule_number    = 100
  egress         = false
  protocol       = "-1"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl" "private_egress" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "private-egress-acl"
  }
}

resource "aws_network_acl_rule" "private_egress_all" {
  network_acl_id = aws_network_acl.private_egress.id
  rule_number    = 100
  egress         = true
  protocol       = "-1"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_subnet_network_acl_association" "private_ingress_assoc" {
  subnet_id      = aws_subnet.private.id
  network_acl_id = aws_network_acl.private_ingress.id
}

resource "aws_subnet_network_acl_association" "private_egress_assoc" {
  subnet_id      = aws_subnet.private.id
  network_acl_id = aws_network_acl.private_egress.id
}
