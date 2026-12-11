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
  description = "The CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "network_acl_ingress_cidr_block" {
  description = "The CIDR block for the ingress rule"
  type        = string
  default     = "10.3.0.0/18"
}

variable "network_acl_egress_cidr_block" {
  description = "The CIDR block for the egress rule"
  type        = string
  default     = "10.3.0.0/18"
}

resource "aws_vpc" "main_vpc" {
  cidr_block = var.vpc_cidr_block

  tags = {
    Name = "MainVPC"
  }
}

resource "aws_network_acl" "main_network_acl" {
  vpc_id = aws_vpc.main_vpc.id

  tags = {
    Name = "MainNetworkACL"
  }
}

resource "aws_network_acl_rule" "ingress_http" {
  network_acl_id = aws_network_acl.main_network_acl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.network_acl_ingress_cidr_block
  from_port      = 80
  to_port        = 80

  tags = {
    Name = "IngressHTTP"
  }
}

resource "aws_network_acl_rule" "egress_https" {
  network_acl_id = aws_network_acl.main_network_acl.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.network_acl_egress_cidr_block
  from_port      = 443
  to_port        = 443

  tags = {
    Name = "EgressHTTPS"
  }
}

output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.main_vpc.id
}

output "network_acl_id" {
  description = "The ID of the Network ACL"
  value       = aws_network_acl.main_network_acl.id
}
