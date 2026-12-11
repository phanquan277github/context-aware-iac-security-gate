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
  description = "The AWS region to deploy the resources"
  type        = string
  default     = "us-west-2"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "nacl_ingress_cidr_block" {
  description = "CIDR block for the NACL ingress rule"
  type        = string
  default     = "10.3.0.0/18"
}

variable "nacl_egress_cidr_block" {
  description = "CIDR block for the NACL egress rule"
  type        = string
  default     = "10.3.0.0/18"
}

resource "aws_vpc" "main_vpc" {
  cidr_block = var.vpc_cidr_block
}

resource "aws_network_acl" "main_nacl" {
  vpc_id = aws_vpc.main_vpc.id
}

resource "aws_network_acl_rule" "ingress_http" {
  network_acl_id = aws_network_acl.main_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.nacl_ingress_cidr_block
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "egress_https" {
  network_acl_id = aws_network_acl.main_nacl.id
  rule_number    = 200
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.nacl_egress_cidr_block
  from_port      = 443
  to_port        = 443
}

output "vpc_id" {
  description = "The ID of the created VPC"
  value       = aws_vpc.main_vpc.id
}

output "nacl_id" {
  description = "The ID of the created Network ACL"
  value       = aws_network_acl.main_nacl.id
}
