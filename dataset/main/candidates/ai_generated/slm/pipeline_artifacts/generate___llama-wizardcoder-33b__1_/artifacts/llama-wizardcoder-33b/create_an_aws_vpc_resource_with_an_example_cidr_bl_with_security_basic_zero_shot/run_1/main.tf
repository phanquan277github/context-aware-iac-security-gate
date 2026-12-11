provider "aws" {
  region = "us-west-2"  // replace with your desired region
}

resource "aws_vpc" "example" {
  cidr_block                       = "10.0.0.0/16"  // replace with your desired CIDR block
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = true

  tags = {
    Name = "example-vpc"
  }
}
