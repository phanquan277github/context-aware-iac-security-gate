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
}

locals {
  name_prefix = var.name_prefix != "" ? var.name_prefix : "example"
}

variable "aws_region" {
  description = "AWS region where resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Prefix to use for naming resources."
  type        = string
  default     = "example"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "route_destination_cidr_block" {
  description = "Destination CIDR block to route through the Internet Gateway."
  type        = string
  default     = "0.0.0.0/0"
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-igw"
  }
}

resource "aws_route_table" "custom" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-custom-rt"
  }
}

resource "aws_route" "igw_route" {
  route_table_id         = aws_route_table.custom.id
  destination_cidr_block = var.route_destination_cidr_block
  gateway_id             = aws_internet_gateway.main.id
}

output "vpc_id" {
  description = "ID of the created VPC."
  value       = aws_vpc.main.id
}

output "internet_gateway_id" {
  description = "ID of the attached Internet Gateway."
  value       = aws_internet_gateway.main.id
}

output "route_table_id" {
  description = "ID of the custom route table."
  value       = aws_route_table.custom.id
}

output "route_destination_cidr_block" {
  description = "Destination CIDR block configured in the route."
  value       = aws_route.igw_route.destination_cidr_block
}
