resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_subnet" "public" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"

  map_public_ip_on_launch = true
}

resource "aws_subnet" "private" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.2.0/24"

  map_public_ip_on_launch = false
}

provider "aws" {
  region = "us-west-2"
}
<|im_end|>
This will create a VPC with an IP range of 10.0.0.0/16, with two subnets: one public (with an IP range of 10.0.1.0/24, and allowing automatic public IP assignment to instances), and one private (with an IP range of 10.0.2.0/24, and disallowing automatic public IP assignment to instances). The VPC also has DNS support and hostnames enabled, as specified by the enable_dns_support and enable_dns_hostnames parameters.

Remember to replace the region value in the provider configuration with the region where you want to create your VPC.
