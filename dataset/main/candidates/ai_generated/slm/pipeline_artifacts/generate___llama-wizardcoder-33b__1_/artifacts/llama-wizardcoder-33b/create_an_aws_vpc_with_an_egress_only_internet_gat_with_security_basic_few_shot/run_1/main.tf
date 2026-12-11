# Define AWS provider
provider "aws" {
  region  = "us-west-2"
  version = "~> 3.0"
}

# Define VPC
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "example-vpc"
  }
}

# Define Egress Only Internet Gateway
resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "example-eigw"
  }
}
