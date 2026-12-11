terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.3"
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "secure_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "secure-vpc"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "aws_network_acl" "secure_nacl" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name        = "secure-nacl"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "aws_network_acl_rule" "ingress_allow_http_internal" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # Protocol number 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "egress_allow_https_internal" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # Protocol number 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}
