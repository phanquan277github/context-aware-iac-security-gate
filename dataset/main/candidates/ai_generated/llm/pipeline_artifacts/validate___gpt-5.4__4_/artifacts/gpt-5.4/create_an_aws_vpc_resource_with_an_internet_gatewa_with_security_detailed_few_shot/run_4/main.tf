terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "secure_vpc" {
  cidr_block                           = "10.0.0.0/16"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "secure-vpc-default-sg"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "secure-vpc-igw"
  }
}

resource "aws_route_table" "custom" {
  vpc_id = aws_vpc.secure_vpc.id

  route {
    cidr_block = "198.51.100.0/24"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "secure-vpc-custom-rt"
  }
}
