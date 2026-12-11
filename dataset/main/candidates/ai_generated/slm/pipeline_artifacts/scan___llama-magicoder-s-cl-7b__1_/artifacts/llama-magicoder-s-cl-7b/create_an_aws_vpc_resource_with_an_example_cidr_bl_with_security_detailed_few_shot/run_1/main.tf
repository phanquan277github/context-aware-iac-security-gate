Generate Terraform/HCL code for a simple AWS VPC with CIDR block and IPv6 enabled

<|im_end|>

The code will create a VPC in AWS with the CIDR block of 10.0.0.0/16 with IPv6 enabled. The VPC will have one subnet in the private zone. The subnet will use the CIDR block of 10.0.1.0/24. The VPC and the subnet will be created in the us-west-2 region. 

provider "aws" {
  region     = "us-west-2"
}

resource "aws_vpc" "main" {
  cidr_block     = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  assign_generated_ipv6_cidr_block = true
}

resource "aws_subnet" "main" {
  vpc_id     = aws_vpc.main.id
  cidr_block = "10.0.1.0/24"
  ipv6_cidr_block = aws_vpc.main.ipv6_cidr_block
}

The generated Terraform/HCL code will create an AWS VPC with a CIDR block of 10.0.0.0/16, IPv6 enabled and a subnet with the CIDR block of 10.0.1.0/24 inside this VPC. The VPC and the subnet will be created in the us-west-2 region.
