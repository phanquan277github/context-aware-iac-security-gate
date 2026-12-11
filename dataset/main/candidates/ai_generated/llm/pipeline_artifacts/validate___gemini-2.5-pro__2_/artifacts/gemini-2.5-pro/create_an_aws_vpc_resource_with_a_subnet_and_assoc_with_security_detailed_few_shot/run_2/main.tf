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

resource "aws_vpc" "secure_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "secure-vpc"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "aws_subnet" "secure_private_subnet" {
  vpc_id                  = aws_vpc.secure_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = false

  tags = {
    Name        = "secure-private-subnet"
    Environment = "production"
    ManagedBy   = "Terraform"
    Tier        = "Private"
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

resource "aws_subnet_network_acl_association" "secure_subnet_nacl_assoc" {
  subnet_id      = aws_subnet.secure_private_subnet.id
  network_acl_id = aws_network_acl.secure_nacl.id
}

# Egress rules for the secure NACL
resource "aws_network_acl_rule" "allow_egress_https" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = true
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "allow_egress_http" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 110
  egress         = true
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "allow_egress_ephemeral" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 120
  egress         = true
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

# Ingress rules for the secure NACL
resource "aws_network_acl_rule" "allow_ingress_ephemeral" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "allow_ingress_internal_ssh" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 110
  egress         = false
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = aws_vpc.secure_vpc.cidr_block # Allow SSH only from within the VPC
  from_port      = 22
  to_port        = 22
}

resource "aws_network_acl_rule" "allow_ingress_internal_https" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 120
  egress         = false
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = aws_vpc.secure_vpc.cidr_block # Allow HTTPS only from within the VPC
  from_port      = 443
  to_port        = 443
}
