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

variable "aws_region" {
  type        = string
  description = "The AWS region to create resources in."
  default     = "us-east-1"
}

variable "project_name" {
  type        = string
  description = "A name for the project to prefix resource names."
  default     = "my-project"
}

variable "vpc_cidr_block" {
  type        = string
  description = "The CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

variable "destination_cidr_block" {
  type        = string
  description = "The destination CIDR block for the route in the custom route table."
  default     = "0.0.0.0/0"
}

variable "common_tags" {
  type        = map(string)
  description = "A map of common tags to apply to all resources."
  default = {
    "Project"     = "my-project"
    "ManagedBy"   = "Terraform"
    "Environment" = "dev"
  }
}

locals {
  name_prefix = "${var.project_name}-vpc"
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    var.common_tags,
    {
      "Name" = local.name_prefix
    }
  )
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.common_tags,
    {
      "Name" = "${local.name_prefix}-igw"
    }
  )
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.common_tags,
    {
      "Name" = "${local.name_prefix}-public-rt"
    }
  )
}

resource "aws_route" "public_internet_access" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = var.destination_cidr_block
  gateway_id             = aws_internet_gateway.main.id

  # This depends_on is not strictly required as Terraform can infer the dependency
  # from gateway_id, but it can make the dependency explicit.
  depends_on = [aws_internet_gateway.main]
}

output "vpc_id" {
  description = "The ID of the created VPC."
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "The CIDR block of the VPC."
  value       = aws_vpc.main.cidr_block
}

output "internet_gateway_id" {
  description = "The ID of the Internet Gateway."
  value       = aws_internet_gateway.main.id
}

output "route_table_id" {
  description = "The ID of the custom public route table."
  value       = aws_route_table.public.id
}
