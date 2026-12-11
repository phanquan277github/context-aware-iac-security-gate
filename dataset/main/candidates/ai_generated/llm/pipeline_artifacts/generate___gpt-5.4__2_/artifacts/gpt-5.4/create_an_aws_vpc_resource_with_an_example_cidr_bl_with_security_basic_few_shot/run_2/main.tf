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
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  description = "IPv4 CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "enable_dns_support" {
  description = "Enable DNS support in the VPC"
  type        = bool
  default     = true
}

variable "enable_dns_hostnames" {
  description = "Enable DNS hostnames in the VPC"
  type        = bool
  default     = true
}

variable "common_tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default = {
    Environment = "example"
    ManagedBy   = "Terraform"
    Security    = "Baseline"
  }
}

resource "aws_vpc" "secure_vpc" {
  cidr_block                       = var.vpc_cidr_block
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = var.enable_dns_support
  enable_dns_hostnames             = var.enable_dns_hostnames

  tags = merge(
    var.common_tags,
    {
      Name = "example-secure-vpc"
    }
  )
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.secure_vpc.id

  # Remove default permissive rules and restrict all traffic
  tags = merge(
    var.common_tags,
    {
      Name = "example-secure-vpc-default-sg"
    }
  )
}

resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.secure_vpc.default_network_acl_id

  # Restrictive default NACL with no allow rules
  tags = merge(
    var.common_tags,
    {
      Name = "example-secure-vpc-default-nacl"
    }
  )
}

resource "aws_default_route_table" "default" {
  default_route_table_id = aws_vpc.secure_vpc.default_route_table_id

  tags = merge(
    var.common_tags,
    {
      Name = "example-secure-vpc-default-rt"
    }
  )
}
