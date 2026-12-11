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
  description = "The AWS region where resources will be created."
  default     = "us-east-1"
}

variable "project_name" {
  type        = string
  description = "The name of the project, used for tagging resources."
  default     = "my-project"
}

variable "vpc_cidr_block" {
  type        = string
  description = "The CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

variable "nacl_ingress_cidr_block" {
  type        = string
  description = "The CIDR block for the ingress Network ACL rule."
  default     = "10.3.0.0/18"
}

variable "nacl_ingress_port" {
  type        = number
  description = "The port for the ingress Network ACL rule."
  default     = 80
}

variable "nacl_egress_cidr_block" {
  type        = string
  description = "The CIDR block for the egress Network ACL rule."
  default     = "10.3.0.0/18"
}

variable "nacl_egress_port" {
  type        = number
  description = "The port for the egress Network ACL rule."
  default     = 443
}

locals {
  tags = {
    Project   = var.project_name
    ManagedBy = "Terraform"
  }
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.tags, {
    Name = "${var.project_name}-vpc"
  })
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.tags, {
    Name = "${var.project_name}-nacl"
  })
}

resource "aws_network_acl_rule" "allow_http_inbound" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.nacl_ingress_cidr_block
  from_port      = var.nacl_ingress_port
  to_port        = var.nacl_ingress_port
}

resource "aws_network_acl_rule" "allow_https_outbound" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.nacl_egress_cidr_block
  from_port      = var.nacl_egress_port
  to_port        = var.nacl_egress_port
}

output "vpc_id" {
  description = "The ID of the created VPC."
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "The CIDR block of the created VPC."
  value       = aws_vpc.main.cidr_block
}

output "network_acl_id" {
  description = "The ID of the created Network ACL."
  value       = aws_network_acl.main.id
}
