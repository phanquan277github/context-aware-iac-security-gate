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

resource "aws_network_acl" "ingress_example" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "example-ingress-nacl"
  }
}

resource "aws_network_acl_rule" "ingress_rule" {
  network_acl_id = aws_network_acl.ingress_example.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  from_port      = 22
  to_port        = 22
  action         = "allow"
  cidr_block     = "10.0.0.0/16"

  tags = {
    Name = "example-ingress-rule"
  }
}

resource "aws_network_acl_rule" "ingress_deny_all" {
  network_acl_id = aws_network_acl.ingress_example.id
  rule_number    = 200
  egress         = false
  protocol       = "-1"
  from_port      = 0
  to_port        = 0
  action         = "deny"
  cidr_block     = "0.0.0.0/0"

  tags = {
    Name = "example-ingress-deny-all"
  }
}

resource "aws_network_acl" "egress_example" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "example-egress-nacl"
  }
}

resource "aws_network_acl_rule" "egress_rule" {
  network_acl_id = aws_network_acl.egress_example.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  from_port      = 80
  to_port        = 80
  action         = "allow"
  cidr_block     = "0.0.0.0/0"

  tags = {
    Name = "example-egress-rule"
  }
}

resource "aws_network_acl_rule" "egress_deny_all" {
  network_acl_id = aws_network_acl.egress_example.id
  rule_number    = 200
  egress         = true
  protocol       = "-1"
  from_port      = 0
  to_port        = 0
  action         = "deny"
  cidr_block     = "0.0.0.0/0"

  tags = {
    Name = "example-egress-deny-all"
  }
}

resource "aws_network_acl_association" "ingress_assoc" {
  network_acl_id = aws_network_acl.ingress_example.id
  subnet_id      = aws_subnet.example.id
}

resource "aws_network_acl_association" "egress_assoc" {
  network_acl_id = aws_network_acl.egress_example.id
  subnet_id      = aws_subnet.example.id
}
