provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  ipv6_cidr_block      = cidrsubnet(data.aws_vpc_ipv6_cidr_block.example.ipv6_cidr_block, 8, 1)
  assign_generated_ipv6_cidr_block = true

  tags = {
    Name = "ExampleVPC"
  }
}

data "aws_vpc_ipv6_cidr_block" "example" {
  vpc_id = aws_vpc.example_vpc.id
}
