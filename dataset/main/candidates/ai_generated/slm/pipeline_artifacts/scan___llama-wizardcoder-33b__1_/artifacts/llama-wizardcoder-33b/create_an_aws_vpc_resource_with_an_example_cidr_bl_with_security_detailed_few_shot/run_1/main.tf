provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block       = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  enable_classiclink       = false
  enable_classiclink_dns_support = false

  assign_generated_ipv6_cidr_block = true

  tags = {
    Name = "example-vpc"
  }
}
