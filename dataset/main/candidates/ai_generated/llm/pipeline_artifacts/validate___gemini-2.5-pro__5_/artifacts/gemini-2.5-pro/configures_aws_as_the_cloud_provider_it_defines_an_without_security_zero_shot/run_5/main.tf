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
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "A name to use as a prefix for resource names and tags."
  type        = string
  default     = "my-project"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "ingress_allowed_cidr" {
  description = "The source CIDR block for the allowed ingress traffic."
  type        = string
  default     = "10.3.0.0/18"
}

variable "egress_allowed_cidr" {
  description = "The destination CIDR block for the allowed egress traffic."
  type        = string
  default     = "10.3.0.0/18"
}

variable "ingress_port_http" {
  description = "The port for allowed HTTP ingress traffic."
  type        = number
  default     = 80
}

variable "egress_port_https" {
  description = "The port for allowed HTTPS egress traffic."
  type        = number
  default     = 443
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-nacl"
  }
}

resource "aws_network_acl_rule" "allow_http_inbound" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.ingress_allowed_cidr
  from_port      = var.ingress_port_http
  to_port        = var.ingress_port_http
}

resource "aws_network_acl_rule" "allow_https_outbound" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.egress_allowed_cidr
  from_port      = var.egress_port_https
  to_port        = var.egress_port_https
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
  description = "The ID of the created Network ACL."
  value       = aws_network_acl.main.id
}
