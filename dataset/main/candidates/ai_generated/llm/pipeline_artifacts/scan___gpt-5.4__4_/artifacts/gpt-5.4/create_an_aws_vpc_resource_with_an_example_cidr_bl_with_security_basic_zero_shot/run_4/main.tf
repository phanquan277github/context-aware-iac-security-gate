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

  default_tags {
    tags = {
      Name        = "secure-example-vpc"
      Environment = "example"
      ManagedBy   = "terraform"
      Security    = "enabled"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "secure_example" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = {
    Name = "secure-example-vpc"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.secure_example.id

  tags = {
    Name = "secure-example-igw"
  }
}

resource "aws_subnet" "public_a" {
  vpc_id                          = aws_vpc.secure_example.id
  availability_zone               = data.aws_availability_zones.available.names[0]
  cidr_block                      = "10.0.0.0/24"
  ipv6_cidr_block                 = cidrsubnet(aws_vpc.secure_example.ipv6_cidr_block, 8, 0)
  map_public_ip_on_launch         = false # Secure alternative: no automatic public IP assignment
  assign_ipv6_address_on_creation = true

  tags = {
    Name = "secure-example-subnet-public-a"
    Tier = "public"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.secure_example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  route {
    ipv6_cidr_block = "::/0"
    gateway_id      = aws_internet_gateway.this.id
  }

  tags = {
    Name = "secure-example-rt-public"
  }
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}
