provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
}

resource "aws_network_acl" "example_network_acl" {
  vpc_id      = aws_vpc.example_vpc.id
  is_default  = false
  subnet_ids  = [aws_subnet.example_subnet.id]  # Ensure to define and link the subnet
}

resource "aws_network_acl_rule" "ingress_http" {
  network_acl_id = aws_network_acl.example_network_acl.id
  rule_number    = 100
  egress         = false
  action         = "allow"
  protocol       = "tcp"
  from_port      = 80
  to_port        = 80
  cidr_block     = "10.3.0.0/18"
}

resource "aws_network_acl_rule" "egress_https" {
  network_acl_id = aws_network_acl.example_network_acl.id
  rule_number    = 200
  egress         = true
  action         = "allow"
  protocol       = "tcp"
  from_port      = 443
  to_port        = 443
  cidr_block     = "10.3.0.0/18"
}
