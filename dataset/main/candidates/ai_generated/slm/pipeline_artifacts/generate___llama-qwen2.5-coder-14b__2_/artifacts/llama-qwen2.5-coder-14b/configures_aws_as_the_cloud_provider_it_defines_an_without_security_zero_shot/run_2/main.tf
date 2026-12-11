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
  description = "The AWS region to deploy the resources"
  default     = "us-west-2"
}

variable "vpc_cidr_block" {
  type        = string
  description = "The CIDR block for the VPC"
  default     = "10.0.0.0/16"
}

variable "network_acl_ingress_cidr_block" {
  type        = string
  description = "The CIDR block for the network ACL ingress rule"
  default     = "10.3.0.0/18"
}

variable "network_acl_egress_cidr_block" {
  type        = string
  description = "The CIDR block for the network ACL egress rule"
  default     = "10.3.0.0/18"
}

variable "network_acl_ingress_port" {
  type        = number
  description = "The port for the network ACL ingress rule"
  default     = 80
}

variable "network_acl_egress_port" {
  type        = number
  description = "The port for the network ACL egress rule"
  default     = 443
}

resource "aws_vpc" "main_vpc" {
  cidr_block = var.vpc_cidr_block
  tags = {
    Name = "main_vpc"
  }
}

resource "aws_network_acl" "main_network_acl" {
  vpc_id = aws_vpc.main_vpc.id

  ingress {
    rule_no               = 100
    protocol              = "tcp"
    from_port             = var.network_acl_ingress_port
    to_port               = var.network_acl_ingress_port
    action                = "allow"
    cidr_block            = var.network_acl_ingress_cidr_block
    egress                = false
  }

  egress {
    rule_no               = 100
    protocol              = "tcp"
    from_port             = var.network_acl_egress_port
    to_port               = var.network_acl_egress_port
    action                = "allow"
    cidr_block            = var.network_acl_egress_cidr_block
    egress                = true
  }

  tags = {
    Name = "main_network_acl"
  }
}

output "vpc_id" {
  description = "The ID of the created VPC"
  value       = aws_vpc.main_vpc.id
}

output "network_acl_id" {
  description = "The ID of the created Network ACL"
  value       = aws_network_acl.main_network_acl.id
}
