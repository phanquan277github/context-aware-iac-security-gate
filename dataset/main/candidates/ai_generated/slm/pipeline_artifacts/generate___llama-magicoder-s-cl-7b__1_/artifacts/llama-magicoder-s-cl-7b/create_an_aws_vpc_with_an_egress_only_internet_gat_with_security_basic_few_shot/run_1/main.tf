Please provide a Terraform script that would create an AWS VPC with an Egress-Only Internet Gateway attached to it.

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "example"
  }
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}
<|im_end|>

The Terraform code above creates a VPC, an Internet Gateway, and an Egress-Only Internet Gateway. The Egress-Only Internet Gateway is attached to the VPC. This configuration fulfills the requirements of creating an Egress-Only Internet Gateway.
