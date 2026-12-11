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
  region = "us-west-2" 
}

variable "vpc_cidr_block" {
  type        = string
  description = "The CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

variable "enable_ipv6" {
  type        = bool
  description = "Whether or not IPv6 is enabled for the VPC."
  default     = true
}

resource "aws_vpc" "example" {
  cidr_block = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true
  instance_tenancy    = "default"
  ipv6_cidr_block      = var.enable_ipv6 ? "2a05:d011db80:85a3:0000:0000:8a2e:0370:7334" : null
}

output "vpc_id" {
  value       = aws_vpc.example.id
  description = "The ID of the VPC."
}
