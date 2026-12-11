terraform {
  required_version = ">= 1.0.9"
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block = "172.30.0.0/16"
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
<|im_end|>
