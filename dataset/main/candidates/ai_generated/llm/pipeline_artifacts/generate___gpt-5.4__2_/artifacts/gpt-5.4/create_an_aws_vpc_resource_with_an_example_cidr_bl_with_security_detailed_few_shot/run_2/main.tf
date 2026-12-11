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
  region = "us-east-1"
}

resource "aws_vpc" "secure_vpc" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_hostnames             = true
  enable_dns_support               = true

  tags = {
    Name        = "secure-vpc"
    Environment = "example"
  }
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "secure-vpc-default-sg"
  }
}
