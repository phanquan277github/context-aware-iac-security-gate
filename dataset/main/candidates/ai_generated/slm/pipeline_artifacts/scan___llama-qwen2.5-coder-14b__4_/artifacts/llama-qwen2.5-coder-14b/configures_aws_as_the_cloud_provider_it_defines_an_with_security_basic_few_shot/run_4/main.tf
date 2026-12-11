provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region where the resources will be deployed"
  type        = string
  default     = "us-west-2"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "internal_cidr" {
  description = "CIDR block for internal network"
  type        = string
  default     = "10.3.0.0/18"
}

resource "aws_vpc" "main_vpc" {
  cidr_block = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "MainVPC"
  }
}

resource "aws_network_acl" "main_network_acl" {
  vpc_id = aws_vpc.main_vpc.id

  ingress {
    rule_number   = 100
    action        = "allow"
    protocol      = "tcp"
    from_port     = 80
    to_port       = 80
    cidr_block    = var.internal_cidr
    egress        = false
  }

  egress {
    rule_number   = 100
    action        = "allow"
    protocol      = "tcp"
    from_port     = 443
    to_port       = 443
    cidr_block    = var.internal_cidr
    egress        = true
  }

  tags = {
    Name = "MainNetworkACL"
  }
}
