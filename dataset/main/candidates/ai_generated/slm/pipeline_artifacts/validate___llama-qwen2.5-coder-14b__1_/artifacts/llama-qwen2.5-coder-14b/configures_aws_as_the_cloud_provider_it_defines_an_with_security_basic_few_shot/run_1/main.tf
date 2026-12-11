provider "aws" {
  region = var.region
}

resource "aws_vpc" "main_vpc" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "${var.environment}-vpc"
  }
}

resource "aws_network_acl" "main_acl" {
  vpc_id = aws_vpc.main_vpc.id

  tags = {
    Name = "${var.environment}-nacl"
  }
}

resource "aws_network_acl_rule" "ingress_rule" {
  network_acl_id = aws_network_acl.main_acl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80

  tags = {
    Name = "${var.environment}-ingress-nacl-rule"
  }
}

resource "aws_network_acl_rule" "egress_rule" {
  network_acl_id = aws_network_acl.main_acl.id
  rule_number    = 200
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443

  tags = {
    Name = "${var.environment}-egress-nacl-rule"
  }
}
