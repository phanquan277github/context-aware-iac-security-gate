terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "main"
  }
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id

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
    Name = "example"
  }
}
