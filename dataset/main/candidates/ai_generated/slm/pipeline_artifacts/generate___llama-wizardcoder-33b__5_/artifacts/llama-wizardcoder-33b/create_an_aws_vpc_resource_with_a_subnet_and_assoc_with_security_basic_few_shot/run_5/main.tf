provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "main"
  }
}

resource "aws_subnet" "main" {
  vpc_id     = aws_vpc.main.id
  cidr_block = "10.0.1.0/24"

  tags = {
    Name = "main"
  }
}

resource "aws_network_acls" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main"
  }
}

resource "aws_network_acl_rule" "ingress" {
  network_acl_id = aws_network_acls.main.id
  rule_number     = 100
  protocol       = "all"
  rule_action     = "allow"
  cidr_block      = "0.0.0.0/0"
  from_port      = 0
  to_port        = 65535

  ingress_rule = "allow_all_ingress"
}

resource "aws_network_acl_rule" "egress" {
  network_acl_id = aws_network_acls.main.id
  rule_number     = 100
  protocol       = "all"
  rule_action     = "allow"
  cidr_block      = "0.0.0.0/0"
  from_port      = 0
  to_port        = 65535

  egress_rule = "allow_all_egress"
}
