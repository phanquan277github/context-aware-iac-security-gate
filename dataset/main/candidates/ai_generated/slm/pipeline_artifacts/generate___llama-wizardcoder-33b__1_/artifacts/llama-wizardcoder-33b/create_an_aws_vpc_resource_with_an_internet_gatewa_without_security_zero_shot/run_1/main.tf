terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  version = ">= 5.0"
  region  = "us-west-2"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "custom_route_cidr" {
  description = "CIDR block for custom route table"
  type        = string
  default     = "0.0.0.0/0"
}

resource "aws_vpc" "example_vpc" {
  cidr_block = var.vpc_cidr_block
}

resource "aws_internet_gateway" "example_igw" {
  vpc_id = aws_vpc.example_vpc.id
}

resource "aws_route_table" "example_rtb" {
  vpc_id = aws_vpc.example_vpc.id

  route {
    cidr_block = var.custom_route_cidr
    gateway_id = aws_internet_gateway.example_igw.id
  }
}
