provider "aws" {
  region = var.region
}

resource "aws_vpc" "secure_vpc" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = var.common_tags
}

resource "aws_subnet" "secure_subnet" {
  vpc_id                  = aws_vpc.secure_vpc.id
  cidr_block              = var.subnet_cidr_block
  map_public_ip_on_launch = false

  tags = var.common_tags
}

resource "aws_network_acl" "secure_nacl" {
  vpc_id = aws_vpc.secure_vpc.id

  egress {
    rule_number   = 100
    action        = "allow"
    protocol      = "-1"
    from_port     = 0
    to_port       = 0
    cidr_block    = var.internal_cidr
    egress        = true
  }

  ingress {
    rule_number   = 100
    action        = "allow"
    protocol      = "6"
    from_port     = 443
    to_port       = 443
    cidr_block    = var.internal_cidr
    egress        = false
  }

  tags = var.common_tags
}

resource "aws_network_acl_association" "secure_nacl_assoc" {
  network_acl_id = aws_network_acl.secure_nacl.id
  subnet_id      = aws_subnet.secure_subnet.id
}
