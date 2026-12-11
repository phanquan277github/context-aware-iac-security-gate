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
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "nacl_ingress_cidr" {
  description = "CIDR block for NACL ingress rule"
  type        = string
  default     = "10.3.0.0/18"
}

variable "nacl_egress_cidr" {
  description = "CIDR block for NACL egress rule"
  type        = string
  default     = "10.3.0.0/18"
}

variable "nacl_ingress_port" {
  description = "Port number for NACL ingress rule"
  type        = number
  default     = 80
}

variable "nacl_egress_port" {
  description = "Port number for NACL egress rule"
  type        = number
  default     = 443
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
    Name = "main-nacl"
  }
}

resource "aws_network_acl_rule" "ingress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  rule_action    = "allow"
  protocol       = "tcp"
  from_port      = var.nacl_ingress_port
  to_port        = var.nacl_ingress_port
  cidr_block     = var.nacl_ingress_cidr
  egress         = false

  tags = {
    Name = "main-nacl-ingress"
  }
}

resource "aws_network_acl_rule" "egress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  rule_action    = "allow"
  protocol       = "tcp"
  from_port      = var.nacl_egress_port
  to_port        = var.nacl_egress_port
  cidr_block     = var.nacl_egress_cidr
  egress         = true

  tags = {
    Name = "main-nacl-egress"
  }
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "network_acl_id" {
  description = "ID of the Network ACL"
  value       = aws_network_acl.main.id
}
