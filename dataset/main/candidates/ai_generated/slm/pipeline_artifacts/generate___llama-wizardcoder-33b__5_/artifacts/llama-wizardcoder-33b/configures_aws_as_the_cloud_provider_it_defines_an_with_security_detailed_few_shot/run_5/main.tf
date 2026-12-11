provider "aws" {
  region  = "us-west-2"
  version = "~> 2.49"
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_network_acls" "example" {
  vpc_id = aws_vpc.main.id
}

resource "aws_network_acl_rule" "ingress" {
  network_acl_id = aws_network_acls.example.id
  rule_number    = 100
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "egress" {
  network_acl_id = aws_network_acls.example.id
  rule_number    = 200
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}
<|im_end|>
