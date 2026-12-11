Generate the code by following the given requirements

# Required Providers
provider "aws" {
  version = ">= 5.0"
}

# Terraform Version
terraform {
  required_version = ">= 1.5.0"

  # Providers
  required_providers {
    aws = ">= 5.0"
  }
}

# Provider Configuration
provider "aws" {
  region = "us-west-2"
}

# Variables
variable "vpc_cidr" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

# Resources
resource "aws_vpc" "example" {
  cidr_block       = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  assign_generated_ipv6_cidr_block = true
}

# Outputs
output "vpc_id" {
  description = "The ID of the created VPC"
  value       = aws_vpc.example.id
}
<|im_end|>
