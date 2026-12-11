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

variable "vpc_cidr" {
  type        = string
  description = "The CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

variable "custom_cidr" {
  type        = string
  description = "The CIDR block for the custom route."
  default     = "0.0.0.0/0"
}

variable "custom_route_gateway" {
  type        = string
  description = "The ID of the Internet Gateway."
  default     = "igw-0abcdef1234567890"
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

resource "aws_route_table" "main" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = var.custom_cidr
    gateway_id = var.custom_route_gateway
  }

  tags = {
    Name = "Main Route Table"
  }
}
