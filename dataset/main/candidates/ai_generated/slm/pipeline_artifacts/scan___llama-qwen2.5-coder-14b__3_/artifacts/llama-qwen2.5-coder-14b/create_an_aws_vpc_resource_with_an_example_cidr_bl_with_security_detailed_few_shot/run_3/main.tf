provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  ipv6_cidr_block      = cidrsubnet(var.vpc_ipv6_block, 8, 0)
  assign_ipv6_address_on_creation = true

  tags = {
    Name = "ExampleVPC"
  }
}
