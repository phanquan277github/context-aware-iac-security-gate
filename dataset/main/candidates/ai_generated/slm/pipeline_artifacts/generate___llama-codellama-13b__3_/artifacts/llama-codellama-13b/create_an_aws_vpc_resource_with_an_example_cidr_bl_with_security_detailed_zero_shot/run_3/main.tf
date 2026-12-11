provider "aws" {
  region = "us-east-2"
}

resource "aws_vpc" "example" {
  cidr_block           = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
}
