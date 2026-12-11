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
      Name        = "secure-vpc"
      Environment = var.environment
      ManagedBy   = "Terraform"
      Security    = "SecurityFirst"
    }
  }
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "vpc_ipv4_cidr" {
  description = "IPv4 CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "vpc_ipv6_netmask_length" {
  description = "Netmask length for the Amazon-provided IPv6 CIDR block"
  type        = number
  default     = 56
}

resource "aws_vpc" "secure" {
  cidr_block                       = var.vpc_ipv4_cidr
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_egress_only_internet_gateway" "ipv6" {
  vpc_id = aws_vpc.secure.id

  tags = {
    Name = "secure-vpc-egress-only-igw"
  }
}
