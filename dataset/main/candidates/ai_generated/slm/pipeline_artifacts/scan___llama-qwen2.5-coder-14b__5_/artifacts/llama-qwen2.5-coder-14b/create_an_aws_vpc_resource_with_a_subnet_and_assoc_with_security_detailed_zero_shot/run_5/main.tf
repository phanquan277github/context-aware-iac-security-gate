provider "aws" {
  region = "us-east-1"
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
  vpc_id               = aws_vpc.main.id
  cidr_block           = "10.0.1.0/24"
  map_public_ip_on_launch = false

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

resource "aws_network_acl_rule" "main_ingress_allow_ssh" {
  network_acl_id = aws_network_acl.main_ingress.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 22
  to_port        = 22

  tags = {
    Name = "main-ingress-allow-ssh"
  }
}

resource "aws_network_acl_rule" "main_ingress_allow_http" {
  network_acl_id = aws_network_acl.main_ingress.id
  rule_number    = 200
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80

  tags = {
    Name = "main-ingress-allow-http"
  }
}

resource "aws_network_acl_rule" "main_egress_allow_ssh" {
  network_acl_id = aws_network_acl.main_egress.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 22
  to_port        = 22

  tags = {
    Name = "main-egress-allow-ssh"
  }
}

resource "aws_network_acl_rule" "main_egress_allow_http" {
  network_acl_id = aws_network_acl.main_egress.id
  rule_number    = 200
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80

  tags = {
    Name = "main-egress-allow-http"
  }
}

resource "aws_network_acl_association" "ingress" {
  network_acl_id = aws_network_acl.main_ingress.id
  subnet_id      = aws_subnet.main.id
}

resource "aws_network_acl_association" "egress" {
  network_acl_id = aws_network_acl.main_egress.id
  subnet_id      = aws_subnet.main.id
}
