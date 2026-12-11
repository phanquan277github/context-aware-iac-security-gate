# Required AWS Provider
provider "aws" {
  region  = "us-west-2"
  version = "~> 2.7"
}

# Create a VPC
resource "aws_vpc" "vpc" {
  cidr_block = "10.0.0.0/16"

  # Enable public access
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "VPC"
  }
}

# Create an Egress-Only Internet Gateway
resource "aws_egress_only_internet_gateway" "gateway" {
  vpc_id = aws_vpc.vpc.id
}
