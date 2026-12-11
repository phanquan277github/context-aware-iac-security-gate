terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_subnet" "private_subnet" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a"

  # CKV_AWS_130: Ensure subnets do not auto-assign public IP addresses.
  map_public_ip_on_launch = false

  tags = {
    Name = "secure-private-subnet"
  }
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  # AVD-AWS-0104: Network ACLs should be associated with a subnet.
  # This is handled by the aws_network_acl_association resource below.
  subnet_ids = [aws_subnet.private_subnet.id]

  tags = {
    Name = "secure-nacl"
  }
}

# CKV2_AWS_1: Ensure network ACLs do not allow ingress from 0.0.0.0/0 to port 22. This rule is for port 80 from a private CIDR.
resource "aws_network_acl_rule" "ingress_allow_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # Protocol "6" is TCP
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "egress_allow_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # Protocol "6" is TCP
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}
