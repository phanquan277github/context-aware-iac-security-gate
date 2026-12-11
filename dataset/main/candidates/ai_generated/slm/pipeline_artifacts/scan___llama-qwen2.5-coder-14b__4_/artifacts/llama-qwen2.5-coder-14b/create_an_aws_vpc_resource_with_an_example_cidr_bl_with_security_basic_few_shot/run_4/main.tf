provider "aws" {
  region = var.region
}

variable "region" {
  description = "The AWS region to deploy the VPC"
  type        = string
  default     = "us-west-2"
}

variable "vpc_name" {
  description = "The name of the VPC"
  type        = string
  default     = "example-vpc"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

resource "aws_vpc" "example" {
  cidr_block = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true
  ipv6_cidr_block      = cidrsubnet(var.vpc_cidr_block, 8, 1)
  ipv6_support         = true

  tags = {
    Name = var.vpc_name
  }
}
