provider "aws" {
  version = "~> 4.0"
  region  = "us-west-2"
}

resource "aws_vpc" "example_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  ipv6_cidr_block      = cidrsubnet(var.ipv6_prefix, 8, 0)

  tags = {
    Name = "ExampleVPC"
  }
}
