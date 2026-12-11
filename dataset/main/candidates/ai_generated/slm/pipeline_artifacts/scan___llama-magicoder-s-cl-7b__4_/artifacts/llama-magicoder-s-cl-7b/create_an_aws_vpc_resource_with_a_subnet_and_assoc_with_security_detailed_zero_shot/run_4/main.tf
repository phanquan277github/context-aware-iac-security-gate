HCL code:

provider "aws" {
  version = "5.3.0"
  region  = "us-east-1"
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public" {
  vpc_id     = aws_vpc.main.id
  cidr_block = "10.0.1.0/24"
}

resource "aws_network_acl" "public" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.public.id]
}

<|im_end|>
This Terraform code creates a VPC with a subnet and a network access list to control ingress and egress traffic. It uses AWS provider version 5.3.0.
