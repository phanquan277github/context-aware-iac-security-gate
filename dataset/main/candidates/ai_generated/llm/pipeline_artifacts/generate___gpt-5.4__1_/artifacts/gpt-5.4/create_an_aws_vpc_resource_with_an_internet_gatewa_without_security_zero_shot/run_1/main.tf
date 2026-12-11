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
  description = "AWS region where resources will be created"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "route_destination_cidr_block" {
  description = "Destination CIDR block to route through the Internet Gateway"
  type        = string
  default     = "0.0.0.0/0"
}

variable "name_prefix" {
  description = "Prefix used for naming resources"
  type        = string
  default     = "example"
}

locals {
  common_tags = {
    Name        = "${var.name_prefix}-vpc"
    ManagedBy   = "Terraform"
    Environment = "dev"
  }
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = local.common_tags
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name        = "${var.name_prefix}-igw"
    ManagedBy   = "Terraform"
    Environment = "dev"
  }
}

resource "aws_route_table" "custom" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name        = "${var.name_prefix}-custom-rt"
    ManagedBy   = "Terraform"
    Environment = "dev"
  }
}

resource "aws_route" "internet_gateway_route" {
  route_table_id         = aws_route_table.custom.id
  destination_cidr_block = var.route_destination_cidr_block
  gateway_id             = aws_internet_gateway.this.id
}

output "vpc_id" {
  description = "ID of the created VPC"
  value       = aws_vpc.this.id
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway attached to the VPC"
  value       = aws_internet_gateway.this.id
}

output "route_table_id" {
  description = "ID of the custom route table"
  value       = aws_route_table.custom.id
}

output "route_destination_cidr_block" {
  description = "Destination CIDR block routed through the Internet Gateway"
  value       = aws_route.internet_gateway_route.destination_cidr_block
}
