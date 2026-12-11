terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Name        = "secure-vpc-nacl"
      Environment = "prod"
      ManagedBy   = "terraform"
    }
  }
}

resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  enable_dns_support               = true
  enable_dns_hostnames             = true
  enable_network_address_usage_metrics = true

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_network_acl" "restricted" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "restricted-nacl"
  }
}

# Ingress: allow TCP/80 only from 10.3.0.0/18
resource "aws_network_acl_rule" "ingress_http_from_specific_cidr" {
  network_acl_id = aws_network_acl.restricted.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

# Egress: allow TCP/443 only to 10.3.0.0/18
resource "aws_network_acl_rule" "egress_https_to_specific_cidr" {
  network_acl_id = aws_network_acl.restricted.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}
