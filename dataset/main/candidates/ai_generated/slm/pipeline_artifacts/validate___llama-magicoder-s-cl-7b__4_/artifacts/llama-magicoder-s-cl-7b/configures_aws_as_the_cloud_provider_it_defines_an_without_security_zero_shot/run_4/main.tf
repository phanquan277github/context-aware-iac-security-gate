provider "aws" {
  version = ">= 5.0"
  region  = "us-east-1"
}

resource "aws_vpc" "my_vpc" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_network_acl" "my_acl" {
  vpc_id     = aws_vpc.my_vpc.id
  subnet_ids = [aws_subnet.my_subnet.id]
}

resource "aws_network_acl_rule" "my_ingress_rule" {
  network_acl_id = aws_network_acl.my_acl.id
  rule_number    = 1
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "my_egress_rule" {
  network_acl_id = aws_network_acl.my_acl.id
  rule_number    = 1
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}
<|im_end|>
