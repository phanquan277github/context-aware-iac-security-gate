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
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_internet_gateway" "secure_igw" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "secure-igw"
  }
}

resource "aws_route_table" "custom_rt" {
  vpc_id = aws_vpc.secure_vpc.id

  route {
    cidr_block = "203.0.113.0/24"
    gateway_id = aws_internet_gateway.secure_igw.id
  }

  tags = {
    Name = "custom-route-table"
  }
}
