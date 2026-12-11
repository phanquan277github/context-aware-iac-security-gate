provider "aws" {
  region = var.region
}

resource "aws_vpc" "secure_vpc" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.environment}-secure-vpc"
  }
}

resource "aws_internet_gateway" "egress_only_igw" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "${var.environment}-egress-only-igw"
  }
}

resource "aws_egress_only_internet_gateway" "egress_only_igw" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "${var.environment}-egress-only-igw"
  }
}
