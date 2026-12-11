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

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_block" {
  description = "The CIDR block for the subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "trusted_ingress_cidr" {
  description = "A trusted CIDR block for HTTPS ingress."
  type        = string
  default     = "172.16.0.0/16" # Example corporate network CIDR, NOT 0.0.0.0/0
}

resource "aws_vpc" "secure_vpc" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "secure-vpc"
    Environment = "production"
  }
}

resource "aws_subnet" "secure_private_subnet" {
  vpc_id                  = aws_vpc.secure_vpc.id
  cidr_block              = var.subnet_cidr_block
  map_public_ip_on_launch = false
  availability_zone       = "us-east-1a"

  tags = {
    Name        = "secure-private-subnet"
    Environment = "production"
  }
}

resource "aws_network_acl" "secure_nacl" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name        = "secure-nacl"
    Environment = "production"
  }
}

resource "aws_subnet_network_acl_association" "secure_nacl_assoc" {
  subnet_id      = aws_subnet.secure_private_subnet.id
  network_acl_id = aws_network_acl.secure_nacl.id
}

# Explicitly allow HTTPS ingress from a trusted network
resource "aws_network_acl_rule" "allow_https_ingress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = var.trusted_ingress_cidr
  from_port      = 443
  to_port        = 443
}

# Allow ephemeral port responses for ingress
resource "aws_network_acl_rule" "allow_ephemeral_ingress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = var.trusted_ingress_cidr
  from_port      = 1024
  to_port        = 65535
}

# Explicitly deny SSH from anywhere (defense in depth for CKV2_AWS_1)
resource "aws_network_acl_rule" "deny_ssh_ingress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 200
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 22
  to_port        = 22
}

# Explicitly deny RDP from anywhere (defense in depth)
resource "aws_network_acl_rule" "deny_rdp_ingress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 210
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 3389
  to_port        = 3389
}

# Explicitly allow HTTPS egress to anywhere (e.g., for patching, API calls)
resource "aws_network_acl_rule" "allow_https_egress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

# Explicitly allow DNS egress to anywhere
resource "aws_network_acl_rule" "allow_dns_egress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 110
  egress         = true
  protocol       = "udp" # 17
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53
}

# Allow ephemeral port responses for egress
resource "aws_network_acl_rule" "allow_ephemeral_egress" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 120
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}
