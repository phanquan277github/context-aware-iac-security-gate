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

resource "aws_subnet" "main" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"

  tags = {
    Name = "main-subnet"
  }
}

resource "aws_network_acl" "main_ingress" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-ingress-acl"
  }
}

resource "aws_network_acl" "main_egress" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-egress-acl"
  }
}

resource "aws_network_acl_rule" "ingress_allow_http" {
  network_acl_id = aws_network_acl.main_ingress.id
  rule_number    = 100
  egress         = false
  action         = "allow"
  protocol       = "tcp"
  from_port      = 80
  to_port        = 80
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_rule" "ingress_allow_https" {
  network_acl_id = aws_network_acl.main_ingress.id
  rule_number    = 200
  egress         = false
  action         = "allow"
  protocol       = "tcp"
  from_port      = 443
  to_port        = 443
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_rule" "egress_allow_outbound" {
  network_acl_id = aws_network_acl.main_egress.id
  rule_number    = 100
  egress         = true
  action         = "allow"
  protocol       = "-1"
  from_port      = 0
  to_port        = 0
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_association" "ingress" {
  network_acl_id = aws_network_acl.main_ingress.id
  subnet_id      = aws_subnet.main.id
}

resource "aws_network_acl_association" "egress" {
  network_acl_id = aws_network_acl.main_egress.id
  subnet_id      = aws_subnet.main.id
}
