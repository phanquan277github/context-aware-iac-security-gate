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

variable "vpc_cidr" {
  type = string
  description = "The CIDR block for the VPC."
  default = "10.0.0.0/16"
}

resource "aws_vpc" "example" {
  cidr_block = var.vpc_cidr
  enable_dns_support = true
  enable_dns_hostnames = true
}

resource "aws_subnet" "example" {
  vpc_id = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id

  subnet_ids = [aws_subnet.example.id]

  egress {
    protocol   = "all"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  ingress {
    protocol   = "all"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }
}

output "vpc_id" {
  value = aws_vpc.example.id
  description = "The ID of the VPC."
}

output "subnet_id" {
  value = aws_subnet.example.id
  description = "The ID of the subnet."
}

output "network_acl_id" {
  value = aws_network_acl.example.id
  description = "The ID of the network ACL."
}
