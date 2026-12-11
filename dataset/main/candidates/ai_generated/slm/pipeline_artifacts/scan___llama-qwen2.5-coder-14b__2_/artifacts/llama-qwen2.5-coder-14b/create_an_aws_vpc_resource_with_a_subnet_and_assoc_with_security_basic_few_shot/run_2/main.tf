provider "aws" {
  region = var.region
}

resource "aws_vpc" "secure_vpc" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "SecureVPC"
  }
}

resource "aws_subnet" "secure_subnet" {
  vpc_id            = aws_vpc.secure_vpc.id
  cidr_block        = var.subnet_cidr
  availability_zone = var.availability_zone

  tags = {
    Name = "SecureSubnet"
  }
}

resource "aws_network_acl" "secure_ingress_acl" {
  vpc_id = aws_vpc.secure_vpc.id

  egress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    from_port  = 80
    to_port    = 80
    cidr_block = var.allowed_ingress_cidr
  }

  ingress {
    rule_no    = 200
    action     = "allow"
    protocol   = "tcp"
    from_port  = 443
    to_port    = 443
    cidr_block = var.allowed_ingress_cidr
  }

  egress {
    rule_no    = 300
    action     = "deny"
    protocol   = "-1"
    cidr_block = "0.0.0.0/0"
  }

  ingress {
    rule_no    = 400
    action     = "deny"
    protocol   = "-1"
    cidr_block = "0.0.0.0/0"
  }

  tags = {
    Name = "SecureIngressACL"
  }
}

resource "aws_network_acl" "secure_egress_acl" {
  vpc_id = aws_vpc.secure_vpc.id

  egress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    from_port  = 443
    to_port    = 443
    cidr_block = var.allowed_egress_cidr
  }

  ingress {
    rule_no    = 200
    action     = "deny"
    protocol   = "-1"
    cidr_block = "0.0.0.0/0"
  }

  egress {
    rule_no    = 300
    action     = "deny"
    protocol   = "-1"
    cidr_block = "0.0.0.0/0"
  }

  ingress {
    rule_no    = 400
    action     = "deny"
    protocol   = "-1"
    cidr_block = "0.0.0.0/0"
  }

  tags = {
    Name = "SecureEgressACL"
  }
}

resource "aws_network_acl_association" "secure_subnet_ingress_assoc" {
  network_acl_id = aws_network_acl.secure_ingress_acl.id
  subnet_id      = aws_subnet.secure_subnet.id
}

resource "aws_network_acl_association" "secure_subnet_egress_assoc" {
  network_acl_id = aws_network_acl.secure_egress_acl.id
  subnet_id      = aws_subnet.secure_subnet.id
}
