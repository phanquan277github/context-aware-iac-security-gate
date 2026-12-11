terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-network-acl"
  }
}

resource "aws_network_acl_rule" "inbound" {
  network_acl_id = aws_network_acl.main.id
  type           = "ingress"
  from_port      = 80
  to_port        = 80
  rule_number    = 100
  cidr_block     = "10.3.0.0/18"
  protocol       = "tcp"
}

resource "aws_network_acl_rule" "outbound" {
  network_acl_id = aws_network_acl.main.id
  type           = "egress"
  from_port      = 443
  to_port        = 443
  rule_number    = 100
  cidr_block     = "10.3.0.0/18"
  protocol       = "tcp"
}
<|im_end|>
