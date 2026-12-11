terraform {
  required_version = ">=1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">=5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "main"
  }
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  egress  {
    protocol   = "tcp"
    rule_no    = 100
    from_port  = 443
    to_port    = 443
    cidr_block = "10.3.0.0/18"
    action     = "allow"
  }

  ingress {
    protocol   = "tcp"
    rule_no    = 200
    from_port  = 80
    to_port    = 80
    cidr_block = "10.3.0.0/18"
    action     = "allow"
  }

  tags = {
    Name = "main"
  }
}
