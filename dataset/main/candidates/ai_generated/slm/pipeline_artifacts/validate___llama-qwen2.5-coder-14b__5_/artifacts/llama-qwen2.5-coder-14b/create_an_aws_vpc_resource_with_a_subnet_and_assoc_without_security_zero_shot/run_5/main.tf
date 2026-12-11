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

variable "vpc_cidr" {
  description = "The CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr" {
  description = "The CIDR block for the subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "tags" {
  description = "A map of tags to assign to the resources"
  type        = map(string)
  default     = {}
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = var.tags
}

resource "aws_subnet" "public" {
  vpc_id               = aws_vpc.main.id
  cidr_block           = var.subnet_cidr
  map_public_ip_on_launch = true
  availability_zone    = "us-west-2a"
  tags                 = var.tags
}

resource "aws_network_acl" "public_ingress" {
  vpc_id = aws_vpc.main.id
  tags   = var.tags
}

resource "aws_network_acl" "public_egress" {
  vpc_id = aws_vpc.main.id
  tags   = var.tags
}

resource "aws_network_acl_rule" "public_ingress_allow_ssh" {
  network_acl_id = aws_network_acl.public_ingress.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 22
  to_port        = 22
  tags           = var.tags
}

resource "aws_network_acl_rule" "public_ingress_allow_http" {
  network_acl_id = aws_network_acl.public_ingress.id
  rule_number    = 200
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
  tags           = var.tags
}

resource "aws_network_acl_rule" "public_egress_allow_outbound" {
  network_acl_id = aws_network_acl.public_egress.id
  rule_number    = 100
  egress         = true
  protocol       = "-1"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
  tags           = var.tags
}

resource "aws_network_acl_association" "public_subnet_ingress" {
  network_acl_id = aws_network_acl.public_ingress.id
  subnet_id      = aws_subnet.public.id
}

resource "aws_network_acl_association" "public_subnet_egress" {
  network_acl_id = aws_network_acl.public_egress.id
  subnet_id      = aws_subnet.public.id
}

output "vpc_id" {
  description = "The ID of the created VPC"
  value       = aws_vpc.main.id
}

output "subnet_id" {
  description = "The ID of the created subnet"
  value       = aws_subnet.public.id
}

output "public_ingress_acl_id" {
  description = "The ID of the public ingress network ACL"
  value       = aws_network_acl.public_ingress.id
}

output "public_egress_acl_id" {
  description = "The ID of the public egress network ACL"
  value       = aws_network_acl.public_egress.id
}
