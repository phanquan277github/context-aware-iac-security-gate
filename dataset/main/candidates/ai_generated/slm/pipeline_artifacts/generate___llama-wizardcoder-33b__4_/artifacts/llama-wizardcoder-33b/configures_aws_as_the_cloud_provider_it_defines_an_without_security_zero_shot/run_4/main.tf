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

resource "aws_vpc" "example_vpc" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_network_acl" "example_nacl" {
  vpc_id = aws_vpc.example_vpc.id

  ingress {
    protocol    = "tcp"
    rule_no     = 100
    action      = "allow"
    cidr_block  = "10.3.0.0/18"
    from_port   = 80
    to_port     = 80
  }

  egress {
    protocol    = "tcp"
    rule_no     = 100
    action      = "allow"
    cidr_block  = "10.3.0.0/18"
    from_port   = 443
    to_port     = 443
  }

  tags = {
    Name = "example_nacl"
  }
}

output "vpc_id" {
  value = aws_vpc.example_vpc.id
}

output "nacl_id" {
  value = aws_network_acl.example_nacl.id
}
