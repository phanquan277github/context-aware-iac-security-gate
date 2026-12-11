provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block       = "10.0.0.0/16"
  instance_tenancy = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true
  
  tags = {
    Name = "example"
  }

  assign_generated_ipv6_cidr_block = true
}
