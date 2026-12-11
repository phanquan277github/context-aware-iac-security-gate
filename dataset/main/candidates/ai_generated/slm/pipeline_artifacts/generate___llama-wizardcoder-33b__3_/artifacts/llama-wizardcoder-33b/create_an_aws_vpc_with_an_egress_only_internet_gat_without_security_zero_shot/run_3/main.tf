terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  version = "~> 5.0"
  region  = "us-west-2"  # change this to your desired region
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"  # change this to your desired CIDR block
}

resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}
