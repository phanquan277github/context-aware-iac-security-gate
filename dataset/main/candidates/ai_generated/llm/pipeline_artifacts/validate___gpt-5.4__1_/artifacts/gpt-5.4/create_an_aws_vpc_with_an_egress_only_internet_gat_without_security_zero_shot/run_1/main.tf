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
  description = "AWS region where resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  description = "IPv4 CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "enable_dns_support" {
  description = "Whether to enable DNS support in the VPC."
  type        = bool
  default     = true
}

variable "enable_dns_hostnames" {
  description = "Whether to enable DNS hostnames in the VPC."
  type        = bool
  default     = true
}

variable "name" {
  description = "Name prefix applied to created resources."
  type        = string
  default     = "example"
}

locals {
  common_tags = {
    Name        = "${var.name}-vpc"
    ManagedBy   = "terraform"
    Environment = "production"
  }
}

resource "aws_vpc" "this" {
  cidr_block                       = var.vpc_cidr_block
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = var.enable_dns_support
  enable_dns_hostnames             = var.enable_dns_hostnames

  tags = local.common_tags
}

resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name      = "${var.name}-eigw"
    ManagedBy = "terraform"
  }
}

output "vpc_id" {
  description = "ID of the created VPC."
  value       = aws_vpc.this.id
}

output "vpc_ipv4_cidr_block" {
  description = "IPv4 CIDR block of the created VPC."
  value       = aws_vpc.this.cidr_block
}

output "vpc_ipv6_cidr_block" {
  description = "IPv6 CIDR block assigned to the created VPC."
  value       = aws_vpc.this.ipv6_cidr_block
}

output "egress_only_internet_gateway_id" {
  description = "ID of the Egress-Only Internet Gateway attached to the VPC."
  value       = aws_egress_only_internet_gateway.this.id
}
