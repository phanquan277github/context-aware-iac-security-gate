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

variable "vpc_name" {
  description = "Name of the VPC"
  type        = string
  default     = "my-vpc"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_name" {
  description = "Name of the subnet"
  type        = string
  default     = "my-subnet"
}

variable "subnet_cidr_block" {
  description = "CIDR block for the subnet"
  type        = string
  default     = "10.0.1.0/24"
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr_block

  tags = {
    Name = var.vpc_name
  }
}

resource "aws_subnet" "main" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.subnet_cidr_block
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name = var.subnet_name
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_network_acl" "ingress" {
  vpc_id = aws_vpc.main.id

  ingress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    from_port  = 22
    to_port    = 22
    cidr_block = "0.0.0.0/0"
  }

  ingress {
    rule_no    = 200
    action     = "allow"
    protocol   = "icmp"
    from_port  = -1
    to_port    = -1
    cidr_block = "0.0.0.0/0"
  }

  tags = {
    Name = "${var.vpc_name}-ingress-acl"
  }
}

resource "aws_network_acl" "egress" {
  vpc_id = aws_vpc.main.id

  egress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    from_port  = 80
    to_port    = 80
    cidr_block = "0.0.0.0/0"
  }

  egress {
    rule_no    = 200
    action     = "allow"
    protocol   = "-1"
    from_port  = 0
    to_port    = 0
    cidr_block = "0.0.0.0/0"
  }

  tags = {
    Name = "${var.vpc_name}-egress-acl"
  }
}

resource "aws_network_acl_association" "ingress" {
  network_acl_id = aws_network_acl.ingress.id
  subnet_id      = aws_subnet.main.id
}

resource "aws_network_acl_association" "egress" {
  network_acl_id = aws_network_acl.egress.id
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

output "ingress_acl_id" {
  description = "ID of the ingress Network ACL"
  value       = aws_network_acl.ingress.id
}

output "egress_acl_id" {
  description = "ID of the egress Network ACL"
  value       = aws_network_acl.egress.id
}
