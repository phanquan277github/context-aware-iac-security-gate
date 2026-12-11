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
  region = var.region
}

variable "region" {
  description = "The AWS region to deploy the VPC"
  type        = string
  default     = "us-west-2"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_block" {
  description = "The CIDR block for the subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "vpc_name" {
  description = "The name of the VPC"
  type        = string
  default     = "my_vpc"
}

variable "subnet_name" {
  description = "The name of the subnet"
  type        = string
  default     = "my_subnet"
}

resource "aws_vpc" "example" {
  cidr_block = var.vpc_cidr_block
  tags = {
    Name = var.vpc_name
  }
}

resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = var.subnet_cidr_block
  tags = {
    Name = var.subnet_name
  }
}

resource "aws_network_acl" "subnet_ingress" {
  vpc_id = aws_vpc.example.id
  tags = {
    Name = "${var.subnet_name}_ingress_acl"
  }
}

resource "aws_network_acl" "subnet_egress" {
  vpc_id = aws_vpc.example.id
  tags = {
    Name = "${var.subnet_name}_egress_acl"
  }
}

resource "aws_network_acl_rule" "subnet_ingress_allow_ssh" {
  network_acl_id = aws_network_acl.subnet_ingress.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  from_port      = 22
  to_port        = 22
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_rule" "subnet_egress_allow_http" {
  network_acl_id = aws_network_acl.subnet_egress.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  from_port      = 80
  to_port        = 80
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_association" "subnet_ingress_association" {
  network_acl_id = aws_network_acl.subnet_ingress.id
  subnet_id      = aws_subnet.example.id
}

resource "aws_network_acl_association" "subnet_egress_association" {
  network_acl_id = aws_network_acl.subnet_egress.id
  subnet_id      = aws_subnet.example.id
}

output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.example.id
}

output "subnet_id" {
  description = "The ID of the subnet"
  value       = aws_subnet.example.id
}

output "ingress_network_acl_id" {
  description = "The ID of the ingress network ACL"
  value       = aws_network_acl.subnet_ingress.id
}

output "egress_network_acl_id" {
  description = "The ID of the egress network ACL"
  value       = aws_network_acl.subnet_egress.id
}
