# This is a sample solution
# Ensure to replace the variables with your own

# Provider configuration
provider "aws" {
  region = "us-east-1"
}

# Create VPC
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

# Attach Egress-Only Internet Gateway
resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}
<|im_end|>
