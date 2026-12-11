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
    tags = var.common_tags
  }
}

variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "route_destination_cidr_block" {
  description = "Destination CIDR block to route through the Internet Gateway"
  type        = string
}

variable "common_tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default     = {}
}

resource "aws_vpc" "secure_vpc" {
  cidr_block                           = var.vpc_cidr_block
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"
  enable_network_address_usage_metrics = true

  tags = merge(
    var.common_tags,
    {
      Name = "secure-vpc"
    }
  )
}

resource "aws_internet_gateway" "secure_igw" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = merge(
    var.common_tags,
    {
      Name = "secure-vpc-igw"
    }
  )
}

resource "aws_route_table" "custom_route_table" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = merge(
    var.common_tags,
    {
      Name = "secure-vpc-custom-rt"
    }
  )
}

resource "aws_route" "igw_route" {
  route_table_id         = aws_route_table.custom_route_table.id
  destination_cidr_block = var.route_destination_cidr_block
  gateway_id             = aws_internet_gateway.secure_igw.id
}
