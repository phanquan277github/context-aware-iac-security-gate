provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_network_acl" "example" {
  vpc_id     = aws_vpc.example.id
  subnet_ids = [aws_subnet.example.id]
}

resource "aws_network_acl_rule" "ingress" {
  network_acl_id = aws_network_acl.example.id
  rule_number    = 1
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "egress" {
  network_acl_id = aws_network_acl.example.id
  rule_number    = 2
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}
<|im_end|>
