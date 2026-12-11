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
  region     = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr_block

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-network-acl"
  }
}

resource "aws_network_acl_rule" "ingress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  protocol       = "tcp"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
  action         = "allow"

  rule_number    = 200
  protocol       = "tcp"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
  action         = "allow"
}

resource "aws_network_acl_rule" "egress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  protocol       = "tcp"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
  action         = "allow"

  rule_number    = 200
  protocol       = "tcp"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
  action         = "allow"
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "network_acl_id" {
  description = "ID of the network ACL"
  value       = aws_network_acl.main.id
}
