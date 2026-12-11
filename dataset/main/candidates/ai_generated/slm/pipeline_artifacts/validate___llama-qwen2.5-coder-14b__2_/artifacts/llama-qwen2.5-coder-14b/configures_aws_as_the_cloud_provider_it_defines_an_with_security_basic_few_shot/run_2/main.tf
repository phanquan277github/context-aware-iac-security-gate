provider "aws" {
  region = var.region
}

variable "region" {
  description = "The AWS region to deploy the resources"
  type        = string
}

variable "vpc_cidr" {
  description = "The CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "nacl_ingress_cidr" {
  description = "The CIDR block for the ingress rule in the NACL"
  type        = string
  default     = "10.3.0.0/18"
}

variable "nacl_egress_cidr" {
  description = "The CIDR block for the egress rule in the NACL"
  type        = string
  default     = "10.3.0.0/18"
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "MainVPC"
  }
}

resource "aws_network_acl" "main_nacl" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "MainNetworkACL"
  }
}

resource "aws_network_acl_rule" "ingress_80" {
  network_acl_id = aws_network_acl.main_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.nacl_ingress_cidr
  from_port      = 80
  to_port        = 80

  tags = {
    Name = "Ingress-80"
  }
}

resource "aws_network_acl_rule" "egress_443" {
  network_acl_id = aws_network_acl.main_nacl.id
  rule_number    = 200
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.nacl_egress_cidr
  from_port      = 443
  to_port        = 443

  tags = {
    Name = "Egress-443"
  }
}
