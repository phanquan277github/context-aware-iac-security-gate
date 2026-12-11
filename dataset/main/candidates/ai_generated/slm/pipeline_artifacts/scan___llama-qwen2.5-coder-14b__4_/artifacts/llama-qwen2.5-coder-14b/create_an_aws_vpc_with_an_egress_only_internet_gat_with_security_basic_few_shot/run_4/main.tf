provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "secure_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_egress_only_internet_gateway" "secure_egress_igw" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "secure-egress-igw"
  }
}
