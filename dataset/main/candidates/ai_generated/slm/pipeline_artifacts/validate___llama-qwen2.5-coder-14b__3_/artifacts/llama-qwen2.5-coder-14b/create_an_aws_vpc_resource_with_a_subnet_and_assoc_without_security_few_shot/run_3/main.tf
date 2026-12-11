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
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr" {
  description = "CIDR block for the subnet"
  type        = string
  default     = "10.0.1.0/24"
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_subnet" "main" {
  vpc_id     = aws_vpc.main.id
  cidr_block = var.subnet_cidr
  availability_zone = "us-east-1a"

  tags = {
    Name = "main-subnet"
  }
}

resource "aws_network_acl" "main_ingress" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-ingress-acl"
  }
}

resource "aws_network_acl" "main_egress" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-egress-acl"
  }
}

resource "aws_network_acl_rule" "allow_all_ingress" {
  network_acl_id = aws_network_acl.main_ingress.id
  rule_number    = 100
  egress         = false
  protocol       = "-1"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"

  tags = {
    Name = "allow-all-ingress"
  }
}

resource "aws_network_acl_rule" "allow_all_egress" {
  network_acl_id = aws_network_acl.main_egress.id
  rule_number    = 100
  egress         = true
  protocol       = "-1"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"

  tags = {
    Name = "allow-all-egress"
  }
}

resource "aws_network_acl_association" "main_ingress" {
  network_acl_id = aws_network_acl.main_ingress.id
  subnet_id      = aws_subnet.main.id
}

resource "aws_network_acl_association" "main_egress" {
  network_acl_id = aws_network_acl.main_egress.id
  subnet_id      = aws_subnet.main.id
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "subnet_id" {
  description = "ID of the subnet"
  value       = aws_subnet.main.id
}
