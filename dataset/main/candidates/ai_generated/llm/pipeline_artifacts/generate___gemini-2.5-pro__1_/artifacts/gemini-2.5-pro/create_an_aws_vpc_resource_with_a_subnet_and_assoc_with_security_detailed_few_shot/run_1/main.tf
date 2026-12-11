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
  map_public_ip_on_launch = false
  availability_zone       = "us-east-1a"

  tags = {
    Name        = "secure-private-subnet"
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

resource "aws_network_acl_association" "secure_subnet_assoc" {
  subnet_id      = aws_subnet.secure_private_subnet.id
  network_acl_id = aws_network_acl.secure_nacl.id
}

# Ingress Rules: Allow specific traffic and deny all else
resource "aws_network_acl_rule" "allow_https_inbound" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "10.10.0.0/16" # Example trusted source CIDR
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "allow_ephemeral_inbound" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

# Egress Rules: Allow specific traffic and deny all else
resource "aws_network_acl_rule" "allow_https_outbound" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "allow_ephemeral_outbound" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "10.10.0.0/16" # Example trusted source CIDR
  from_port      = 1024
  to_port        = 65535
}
