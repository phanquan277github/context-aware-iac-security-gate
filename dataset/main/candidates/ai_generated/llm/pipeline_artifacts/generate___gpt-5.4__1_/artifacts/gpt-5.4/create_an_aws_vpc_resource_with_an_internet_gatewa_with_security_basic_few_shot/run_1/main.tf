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
  description = "AWS region for resources"
  type        = string
}

variable "environment" {
  description = "Environment name"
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
  enable_network_address_usage_metrics = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc"
  })
}

resource "aws_internet_gateway" "secure_igw" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-igw"
  })
}

resource "aws_route_table" "custom" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-custom-rt"
  })
}

resource "aws_route" "custom_cidr_via_igw" {
  route_table_id         = aws_route_table.custom.id
  destination_cidr_block = var.route_destination_cidr_block
  gateway_id             = aws_internet_gateway.secure_igw.id
}
