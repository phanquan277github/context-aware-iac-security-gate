terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"  // You may need to change this to your desired AWS region.
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id

  rule {
    egress         = true
    protocol      = "tcp"
    rule_no       = 2
    from_port     = 443
    to_port      = 443
    cidr_block    = "10.3.0.0/18"
    action        = "allow"
  }

  rule {
    egress         = false
    protocol      = "tcp"
    rule_no       = 2
    from_port     = 80
    to_port      = 80
    cidr_block    = "10.3.0.0/18"
    action        = "allow"
  }

  tags = {
    Name = "example"
  }
}
