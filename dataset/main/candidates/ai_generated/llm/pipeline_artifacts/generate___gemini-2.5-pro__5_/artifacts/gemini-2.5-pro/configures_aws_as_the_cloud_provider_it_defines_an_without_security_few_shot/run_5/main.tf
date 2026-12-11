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
}

variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "acl_rule_cidr_block" {
  description = "The CIDR block for the Network ACL rules."
  type        = string
  default     = "10.3.0.0/18"
}

variable "project_name" {
  description = "The name of the project, used for tagging resources."
  type        = string
  default     = "vpc-nacl-demo"
}

# Creates a Virtual Private Cloud (VPC)
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# Creates a Network Access Control List (NACL) for the VPC
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-nacl"
  }
}

# Ingress rule to allow inbound HTTP traffic from a specific CIDR
resource "aws_network_acl_rule" "inbound_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # Protocol number for TCP is 6
  rule_action    = "allow"
  cidr_block     = var.acl_rule_cidr_block
  from_port      = 80
  to_port        = 80
}

# Egress rule to allow outbound HTTPS traffic to a specific CIDR
resource "aws_network_acl_rule" "outbound_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # Protocol number for TCP is 6
  rule_action    = "allow"
  cidr_block     = var.acl_rule_cidr_block
  from_port      = 443
  to_port        = 443
}

output "vpc_id" {
  description = "The ID of the created VPC."
  value       = aws_vpc.main.id
}

output "network_acl_id" {
  description = "The ID of the created Network ACL."
  value       = aws_network_acl.main.id
}
