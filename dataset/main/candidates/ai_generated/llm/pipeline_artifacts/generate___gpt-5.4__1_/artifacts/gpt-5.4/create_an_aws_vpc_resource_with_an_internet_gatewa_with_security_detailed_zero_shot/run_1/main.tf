terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "this" {
  cidr_block                           = "10.0.0.0/16"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "secure-vpc-igw"
  }
}

resource "aws_route_table" "custom" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "secure-vpc-custom-rt"
  }
}

resource "aws_route" "specific_cidr_via_igw" {
  route_table_id         = aws_route_table.custom.id
  destination_cidr_block = "203.0.113.0/24"
  gateway_id             = aws_internet_gateway.this.id
}
