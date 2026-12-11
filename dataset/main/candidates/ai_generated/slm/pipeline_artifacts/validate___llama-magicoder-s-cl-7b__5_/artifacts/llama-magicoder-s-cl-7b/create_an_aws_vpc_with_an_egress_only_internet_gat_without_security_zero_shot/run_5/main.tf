Terraform v1.1.7

provider "aws" {
  version = "~> 5.0"
  region  = "us-west-2"
}

terraform {
  required_providers {
    aws = "~> 5.0"
  }

  required_version = ">= 1.5.0"
}

resource "aws_vpc" "this" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "VPC"
  }
}

resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
}

output "vpc_id" {
  value = aws_vpc.this.id
}

output "eigw_id" {
  value = aws_egress_only_internet_gateway.this.id
}
<|im_end|>
