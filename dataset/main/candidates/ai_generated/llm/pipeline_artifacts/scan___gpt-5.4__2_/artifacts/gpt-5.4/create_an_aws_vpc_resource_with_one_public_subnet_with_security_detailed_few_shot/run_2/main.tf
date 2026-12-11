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
  region = var.aws_region

  default_tags {
    tags = {
      Name        = "secure-vpc-stack"
      Environment = "prod"
      ManagedBy   = "terraform"
    }
  }
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

resource "aws_vpc" "main" {
  cidr_block                           = "10.0.0.0/16"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  instance_tenancy                     = "default"
  assign_generated_ipv6_cidr_block     = false

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-vpc-default-sg"
  }
}

resource "aws_subnet" "public" {
  vpc_id                            = aws_vpc.main.id
  cidr_block                        = "10.0.1.0/24"
  availability_zone                 = "${var.aws_region}a"
  map_public_ip_on_launch           = false
  assign_ipv6_address_on_creation   = false
  private_dns_hostname_type_on_launch = "ip-name"

  tags = {
    Name = "public-subnet"
    Tier = "public"
  }
}

resource "aws_subnet" "private" {
  vpc_id                            = aws_vpc.main.id
  cidr_block                        = "10.0.2.0/24"
  availability_zone                 = "${var.aws_region}b"
  map_public_ip_on_launch           = false
  assign_ipv6_address_on_creation   = false
  private_dns_hostname_type_on_launch = "ip-name"

  tags = {
    Name = "private-subnet"
    Tier = "private"
  }
}
