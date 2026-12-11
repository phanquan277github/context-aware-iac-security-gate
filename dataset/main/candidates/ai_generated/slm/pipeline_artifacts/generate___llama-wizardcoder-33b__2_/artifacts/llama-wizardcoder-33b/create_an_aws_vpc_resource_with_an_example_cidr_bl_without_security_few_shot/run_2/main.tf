terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">=4.0"
    }
  }
}

provider "aws" {
  region = "us-west-2" 
}

resource "aws_vpc" "example" {
  cidr_block       = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "example-vpc"
  }

  # IPv6 association can be enabled here
  assign_generated_ipv6_cidr_block = true
}
