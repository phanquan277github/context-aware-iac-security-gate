resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr
  tags = {
    Name = var.vpc_name
  }
}

resource "aws_subnet" "subnet_public" {
  vpc_id     = aws_vpc.main.id
  cidr_block = var.subnet_public_cidr
  availability_zone = var.subnet_public_az
  tags = {
    Name = var.subnet_public_name
  }
}

resource "aws_network_acl" "subnet_public" {
  vpc_id = aws_vpc.main.id
  subnet_ids = [aws_subnet.subnet_public.id]
  tags = {
    Name = "${var.subnet_public_name}-acl"
  }
}

resource "aws_network_acl_rule" "allow_https_public" {
  network_acl_id = aws_network_acl.subnet_public.id
  rule_number = 100
  egress      = false
  protocol    = "tcp"
  rule_action = "allow"
  cidr_block  = var.ingress_cidr
  from_port   = 443
  to_port     = 443
}

resource "aws_network_acl_rule" "allow_https_egress" {
  network_acl_id = aws_network_acl.subnet_public.id
  rule_number = 100
  egress      = true
  protocol    = "tcp"
  rule_action = "allow"
  cidr_block  = var.egress_cidr
  from_port   = 443
  to_port     = 443
}

resource "aws_subnet" "subnet_private" {
  vpc_id     = aws_vpc.main.id
  cidr_block = var.subnet_private_cidr
  availability_zone = var.subnet_private_az
  tags = {
    Name = var.subnet_private_name
  }
}

resource "aws_network_acl" "subnet_private" {
  vpc_id = aws_vpc.main.id
  subnet_ids = [aws_subnet.subnet_private.id]
  tags = {
    Name = "${var.subnet_private_name}-acl"
  }
}

resource "aws_network_acl_rule" "allow_https_private" {
  network_acl_id = aws_network_acl.subnet_private.id
  rule_number = 100
  egress      = false
  protocol    = "tcp"
  rule_action = "allow"
  cidr_block  = var.ingress_cidr
  from_port   = 443
  to_port     = 443
}

resource "aws_network_acl_rule" "allow_https_egress_private" {
  network_acl_id = aws_network_acl.subnet_private.id
  rule_number = 100
  egress      = true
  protocol    = "tcp"
  rule_action = "allow"
  cidr_block  = var.egress_cidr
  from_port   = 443
  to_port     = 443
}
