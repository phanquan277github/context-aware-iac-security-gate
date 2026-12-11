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

variable "cidr_block" {
  type        = string
  description = "AWS VPC CIDR block"
  default     = "10.0.0.0/16"
}

variable "ingress_tcp_port" {
  type        = number
  description = "TCP ingress port"
  default     = 80
}

variable "egress_tcp_port" {
  type        = number
  description = "TCP egress port"
  default     = 443
}

locals {
  ingress_tcp_cidr_block = "10.3.0.0/18"
  egress_tcp_cidr_block  = "10.3.0.0/18"
}

resource "aws_vpc" "main" {
  cidr_block = var.cidr_block
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  ingress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = local.ingress_tcp_cidr_block
    from_port  = var.ingress_tcp_port
    to_port    = var.ingress_tcp_port
  }

  egress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = local.egress_tcp_cidr_block
    from_port  = var.egress_tcp_port
    to_port    = var.egress_tcp_port
  }
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "network_acl_id" {
  value = aws_network_acl.main.id
}
