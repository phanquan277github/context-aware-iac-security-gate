terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = "us-west-2"  // replace with your region
}

resource "aws_vpc" "example" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = {
    Name = "example-vpc"
  }
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id
  tags = {
    Name = "example-acl"
  }
}

resource "aws_network_acl_rule" "example_ingress" {
  network_acl_id = aws_network_acl.example.id
  rule_number     = 100
  protocol        = "tcp"
  rule_action     = "allow"
  cidr_block      = "10.3.0.0/18"
  from_port       = 80
  to_port         = 80
}

resource "aws_network_acl_rule" "example_egress" {
  network_acl_id = aws_network_acl.example.id
  rule_number     = 200
  protocol        = "tcp"
  rule_action     = "allow"
  cidr_block      = "10.3.0.0/18"
  from_port       = 443
  to_port         = 443
}
