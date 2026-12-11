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
  region = "us-west-2"
}

variable "vpc_cidr_block" {
  type        = string
  description = "The CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr_block
}

resource "aws_network_acl" "acl" {
  vpc_id = aws_vpc.main.id
}

resource "aws_network_acl_rule" "ingress" {
  network_acl_id = aws_network_acl.acl.id
  rule_number    = 100
  protocol      = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "egress" {
  network_acl_id = aws_network_acl.acl.id
  rule_number    = 200
  protocol      = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}
