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
  region = "us-west-2"  # Specify your desired AWS region
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "network_acl_ingress_cidr" {
  description = "CIDR block for ingress rules in the network ACL"
  type        = string
  default     = "10.3.0.0/18"
}

variable "network_acl_egress_cidr" {
  description = "CIDR block for egress rules in the network ACL"
  type        = string
  default     = "10.3.0.0/18"
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr_block

  tags = {
    Name = "MainVPC"
  }
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "MainNetworkACL"
  }
}

resource "aws_network_acl_rule" "ingress_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  action         = "allow"
  protocol       = "tcp"
  rule_type      = "ingress"
  from_port      = 80
  to_port        = 80
  cidr_block     = var.network_acl_ingress_cidr
}

resource "aws_network_acl_rule" "egress_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  action         = "allow"
  protocol       = "tcp"
  rule_type      = "egress"
  from_port      = 443
  to_port        = 443
  cidr_block     = var.network_acl_egress_cidr
}

output "vpc_id" {
  description = "ID of the created VPC"
  value       = aws_vpc.main.id
}

output "network_acl_id" {
  description = "ID of the created Network ACL"
  value       = aws_network_acl.main.id
}
