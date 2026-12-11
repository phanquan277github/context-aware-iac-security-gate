provider "aws" {
  region = var.region
}

variable "region" {
  description = "AWS region"
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
}

variable "subnet_cidr" {
  description = "Subnet CIDR block"
  type        = string
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = var.common_tags
}

resource "aws_subnet" "main" {
  vpc_id               = aws_vpc.main.id
  cidr_block           = var.subnet_cidr
  map_public_ip_on_launch = false

  tags = var.common_tags
}

resource "aws_network_acl" "main_ingress" {
  vpc_id = aws_vpc.main.id

  tags = var.common_tags
}

resource "aws_network_acl" "main_egress" {
  vpc_id = aws_vpc.main.id

  tags = var.common_tags
}

resource "aws_network_acl_rule" "ingress_allow_https" {
  network_acl_id = aws_network_acl.main_ingress.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  from_port      = 443
  to_port        = 443
  action         = "allow"
  cidr_block     = var.internal_cidr
}

resource "aws_network_acl_rule" "ingress_allow_ssh" {
  network_acl_id = aws_network_acl.main_ingress.id
  rule_number    = 200
  egress         = false
  protocol       = "tcp"
  from_port      = 22
  to_port        = 22
  action         = "allow"
  cidr_block     = var.internal_cidr
}

resource "aws_network_acl_rule" "egress_allow_https" {
  network_acl_id = aws_network_acl.main_egress.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  from_port      = 443
  to_port        = 443
  action         = "allow"
  cidr_block     = var.internal_cidr
}

resource "aws_network_acl_association" "main_ingress" {
  network_acl_id = aws_network_acl.main_ingress.id
  subnet_id      = aws_subnet.main.id
}

resource "aws_network_acl_association" "main_egress" {
  network_acl_id = aws_network_acl.main_egress.id
  subnet_id      = aws_subnet.main.id
}
