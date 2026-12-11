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

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
}

resource "aws_vpc" "this" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "Example VPC"
  }
}

resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags = {
    Name = "Example Egress-Only Internet Gateway"
  }
}

output "vpc_id" {
  value = aws_vpc.this.id
}

output "egress_only_internet_gateway_id" {
  value = aws_egress_only_internet_gateway.this.id
}
