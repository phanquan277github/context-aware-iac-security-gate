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
  region = "us-west-2" // replace with your region
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16" // replace with your desired CIDR block
}

resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

output "vpc_id" {
  value = aws_vpc.example.id
}

output "egress_only_internet_gateway_id" {
  value = aws_egress_only_internet_gateway.example.id
}
