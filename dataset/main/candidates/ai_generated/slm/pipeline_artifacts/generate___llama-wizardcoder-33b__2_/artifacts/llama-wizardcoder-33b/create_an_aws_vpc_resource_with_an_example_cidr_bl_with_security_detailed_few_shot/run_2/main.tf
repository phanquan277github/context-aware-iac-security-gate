# Provide AWS provider credentials
provider "aws" {
  region     = "your-region"
  access_key = "your-access-key"
  secret_key = "your-secret-key"
}

# Create a VPC
resource "aws_vpc" "example_vpc" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true
}
