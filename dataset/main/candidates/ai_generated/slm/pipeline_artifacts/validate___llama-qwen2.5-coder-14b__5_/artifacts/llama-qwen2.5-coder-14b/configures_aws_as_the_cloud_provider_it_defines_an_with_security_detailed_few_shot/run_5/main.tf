provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "example-vpc"
  }
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "example-nacl"
  }
}

resource "aws_network_acl_rule" "ingress_80" {
  network_acl_id = aws_network_acl.example.id
  rule_number    = 100
  rule_action    = "allow"
  protocol       = "tcp"
  from_port      = 80
  to_port        = 80
  cidr_block     = "10.3.0.0/18"
  egress         = false
}

resource "aws_network_acl_rule" "egress_443" {
  network_acl_id = aws_network_acl.example.id
  rule_number    = 100
  rule_action    = "allow"
  protocol       = "tcp"
  from_port      = 443
  to_port        = 443
  cidr_block     = "10.3.0.0/18"
  egress         = true
}
