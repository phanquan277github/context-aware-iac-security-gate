terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-west-2"
}

variable "vpc_cidr_block" {
  type        = string
  description = "The CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

variable "network_acl_ingress_rule" {
  type = list(object({
    cidr_block = string
    from_port  = number
    to_port    = number
    protocol   = string
  }))
  description = "Inbound rules for the network ACL."
  default     = [{
    cidr_block = "10.3.0.0/18"
    from_port  = 80
    to_port    = 80
    protocol   = "tcp"
  }]
}

variable "network_acl_egress_rule" {
  type = list(object({
    cidr_block = string
    from_port  = number
    to_port    = number
    protocol   = string
  }))
  description = "Outbound rules for the network ACL."
  default     = [{
    cidr_block = "10.3.0.0/18"
    from_port  = 443
    to_port    = 443
    protocol   = "tcp"
  }]
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr_block
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  ingress {
    protocol    = var.network_acl_ingress_rule[0].protocol
    rule_no     = 100
    from_port   = var.network_acl_ingress_rule[0].from_port
    to_port     = var.network_acl_ingress_rule[0].to_port
    action      = "allow"
    cidr_block  = var.network_acl_ingress_rule[0].cidr_block
    ipv6_cidr_block = null
  }

  egress {
    protocol    = var.network_acl_egress_rule[0].protocol
    rule_no     = 100
    from_port   = var.network_acl_egress_rule[0].from_port
    to_port     = var.network_acl_egress_rule[0].to_port
    action      = "allow"
    cidr_block  = var.network_acl_egress_rule[0].cidr_block
    ipv6_cidr_block = null
  }

  tags = {
    Name = "main"
  }
}
