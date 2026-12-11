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
  type        = string
  description = "The AWS region to deploy the resources in."
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  type        = string
  description = "The CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

variable "acl_target_cidr_block" {
  type        = string
  description = "The target CIDR block for the network ACL rules."
  default     = "10.3.0.0/18"
}

variable "project_name" {
  type        = string
  description = "The name of the project, used for tagging resources."
  default     = "example-project"
}

variable "environment" {
  type        = string
  description = "The environment for the deployment (e.g., dev, staging, prod)."
  default     = "dev"
}

locals {
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.common_tags,
    {
      Name = "${var.project_name}-vpc"
    }
  )
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.common_tags,
    {
      Name = "${var.project_name}-nacl"
    }
  )
}

resource "aws_network_acl_rule" "allow_http_ingress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.acl_target_cidr_block
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "allow_https_egress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.acl_target_cidr_block
  from_port      = 443
  to_port        = 443
}

output "vpc_id" {
  description = "The ID of the created VPC."
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "The CIDR block of the VPC."
  value       = aws_vpc.main.cidr_block
}

output "network_acl_id" {
  description = "The ID of the network ACL."
  value       = aws_network_acl.main.id
}
