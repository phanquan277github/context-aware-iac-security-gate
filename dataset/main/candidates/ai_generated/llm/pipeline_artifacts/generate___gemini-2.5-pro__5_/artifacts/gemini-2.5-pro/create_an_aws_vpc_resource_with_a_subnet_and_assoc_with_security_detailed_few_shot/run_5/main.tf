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
  # Default tags for all resources to improve trackability and management.
  default_tags {
    tags = {
      ManagedBy   = "Terraform"
      Environment = "Security-Hardened"
    }
  }
}

# A secure, non-default VPC.
resource "aws_vpc" "secure_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "secure-vpc"
  }
}

# A secure private subnet that does not assign public IPs.
# AVD-AWS-0164, CKV_AWS_130: Ensure subnets do not map public IP on launch.
resource "aws_subnet" "secure_private_subnet" {
  vpc_id                  = aws_vpc.secure_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = false

  tags = {
    Name = "secure-private-subnet-a"
  }
}

# A dedicated, non-default Network ACL.
# It's a best practice to create and manage custom NACLs rather than modifying the default one.
# By default, without rules, it denies all traffic.
resource "aws_network_acl" "secure_nacl" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "secure-private-nacl"
  }
}

# Explicitly associate the subnet with the new, secure NACL.
resource "aws_subnet_network_acl_association" "secure_nacl_association" {
  subnet_id      = aws_subnet.secure_private_subnet.id
  network_acl_id = aws_network_acl.secure_nacl.id
}

# --- Ingress Rules (Stateful firewalls like Security Groups are preferred for instance-level rules) ---

# CKV2_AWS_1: Ensure Network ACLs do not allow ingress from 0.0.0.0/0 to port 22.
# This rule explicitly denies public SSH access.
resource "aws_network_acl_rule" "deny_public_ssh_ingress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 22
  to_port        = 22
}

# This rule explicitly denies public RDP access.
resource "aws_network_acl_rule" "deny_public_rdp_ingress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp"
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 3389
  to_port        = 3389
}

# Allow all ingress traffic from within the VPC for internal communication.
resource "aws_network_acl_rule" "allow_internal_vpc_ingress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 200
  egress         = false
  protocol       = "-1" # All protocols
  rule_action    = "allow"
  cidr_block     = aws_vpc.secure_vpc.cidr_block
  from_port      = 0
  to_port        = 0
}

# Allow inbound return traffic on ephemeral ports from the internet.
# This is required for connections initiated from within the subnet to receive responses.
resource "aws_network_acl_rule" "allow_ephemeral_ingress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 210
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

# --- Egress Rules ---

# Allow all egress traffic to destinations within the VPC for internal communication.
resource "aws_network_acl_rule" "allow_internal_vpc_egress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = true
  protocol       = "-1" # All protocols
  rule_action    = "allow"
  cidr_block     = aws_vpc.secure_vpc.cidr_block
  from_port      = 0
  to_port        = 0
}

# Allow egress traffic for HTTP for patches, updates, etc. (via NAT Gateway).
resource "aws_network_acl_rule" "allow_http_egress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
}

# Allow egress traffic for HTTPS for patches, updates, etc. (via NAT Gateway).
resource "aws_network_acl_rule" "allow_https_egress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 120
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}
