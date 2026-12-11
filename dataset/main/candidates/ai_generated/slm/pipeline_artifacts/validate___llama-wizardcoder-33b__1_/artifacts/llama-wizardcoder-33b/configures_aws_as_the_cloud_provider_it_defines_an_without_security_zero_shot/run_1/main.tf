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
  region     = "<region>"
  access_key = "<access_key>"
  secret_key = "<secret_key>"
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block for the VPC"
  default     = "10.0.0.0/16"
}

variable "network_acl_rules" {
  type = list(object({
    type         = string
    action      = string
    protocol    = string
    cidr_block  = string
    from_port   = number
    to_port     = number
  }))
  default = [
    {
      type        = "ingress"
      action      = "allow"
      protocol    = "tcp"
      cidr_block  = "10.3.0.0/18"
      from_port   = 80
      to_port     = 80
    },
    {
      type        = "egress"
      action      = "allow"
      protocol    = "tcp"
      cidr_block  = "10.3.0.0/18"
      from_port   = 443
      to_port     = 443
    },
  ]
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  dynamic "ingress" {
    for_each = var.network_acl_rules
    content {
      rule_number = ingress.value["rule_number"]
      protocol    = ingress.value["protocol"]
      rule_action = ingress.value["action"]
      cidr_block  = ingress.value["cidr_block"]
      from_port   = ingress.value["from_port"]
      to_port     = ingress.value["to_port"]
    }
  }

  dynamic "egress" {
    for_each = var.network_acl_rules
    content {
      rule_number = egress.value["rule_number"]
      protocol    = egress.value["protocol"]
      rule_action = egress.value["action"]
      cidr_block  = egress.value["cidr_block"]
      from_port   = egress.value["from_port"]
      to_port     = egress.value["to_port"]
    }
  }

  tags = {
    Name = "main"
  }
}
