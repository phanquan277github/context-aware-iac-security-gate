# provider.tf
provider "aws" {
  region  = "us-west-2"
}

# resource.tf
resource "aws_vpc" "example" {
  cidr_block                      = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  
  tags = {
    Name = "example-vpc"
  }
}
