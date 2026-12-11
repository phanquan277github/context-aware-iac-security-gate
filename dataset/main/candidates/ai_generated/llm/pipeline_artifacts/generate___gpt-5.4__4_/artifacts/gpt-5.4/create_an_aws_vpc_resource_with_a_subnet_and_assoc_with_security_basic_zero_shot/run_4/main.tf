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
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "secure-vpc"
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr" {
  description = "CIDR block for the private subnet"
  type        = string
  default     = "10.0.1.0/24"
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "secure_vpc" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_subnet" "private_subnet" {
  vpc_id                  = aws_vpc.secure_vpc.id
  cidr_block              = var.subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false # Prevent public IP assignment by default

  tags = {
    Name = "secure-private-subnet"
    Tier = "private"
  }
}

resource "aws_network_acl" "private_subnet_acl" {
  vpc_id     = aws_vpc.secure_vpc.id
  subnet_ids = [aws_subnet.private_subnet.id]

  tags = {
    Name = "secure-private-subnet-acl"
  }
}

# Ingress: allow HTTPS responses/established ephemeral traffic from within VPC only
resource "aws_network_acl_rule" "ingress_ephemeral_from_vpc" {
  network_acl_id = aws_network_acl.private_subnet_acl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.vpc_cidr
  from_port      = 1024
  to_port        = 65535
}

# Ingress: allow internal HTTPS traffic only from within the VPC
resource "aws_network_acl_rule" "ingress_https_from_vpc" {
  network_acl_id = aws_network_acl.private_subnet_acl.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.vpc_cidr
  from_port      = 443
  to_port        = 443
}

# Egress: allow outbound HTTPS only
resource "aws_network_acl_rule" "egress_https" {
  network_acl_id = aws_network_acl.private_subnet_acl.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

# Egress: allow outbound ephemeral ports for return traffic
resource "aws_network_acl_rule" "egress_ephemeral" {
  network_acl_id = aws_network_acl.private_subnet_acl.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}
