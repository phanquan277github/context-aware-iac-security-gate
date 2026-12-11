terraform  {
  required_version = ">=1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">=5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"  # Change this to your region
}

resource "aws_vpc" "example" {
  cidr_block       = "10.0.0.0/16"  # Change this to your desired CIDR block
  enable_dns_support   = true
  enable_dns_hostnames = true
  instance_tenancy = "default"

  tags = {
    Name = "example-vpc"  # Change this to your desired VPC name
  }
}
