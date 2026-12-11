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
  version = ">= 5.0"
  region  = "us-west-2"
}

variable "vpc_cidr_block" {
  type        = string
  description = "The CIDR block for the VPC."
}

variable "subnet_cidr_blocks" {
  type        = list(string)
  description = "A list of CIDR blocks for the subnets."
}

resource "aws_vpc" "example" {
  cidr_block = var.vpc_cidr_block
}

resource "aws_subnet" "example" {
  for_each = toset(var.subnet_cidr_blocks)

  cidr_block = each.value
  vpc_id    = aws_vpc.example.id
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_network_acl_rule" "ingress" {
  network_acl_id = aws_network_acl.example.id
  rule_number    = 100
  protocol      = "all"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}

resource "aws_network_acl_rule" "egress" {
  network_acl_id = aws_network_acl.example.id
  rule_number    = 100
  protocol      = "all"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}

output "vpc_id" {
  value = aws_vpc.example.id
}

output "subnet_ids" {
  value = tolist(aws_subnet.example[*].id)
}

output "network_acl_id" {
  value = aws_network_acl.example.id
}
