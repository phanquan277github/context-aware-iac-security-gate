# This is a simple way to create a VPC with an Egress-Only Internet Gateway

provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true

  # Egress Only Internet Gateway
  # Please note that this feature is currently in preview and might require an opt-in process.
  # You can request for this feature in your AWS Support case.
  # The following example is not valid Terraform HCL, as it's not supported by AWS yet.
  # You need to use a provider which supports Egress Only Internet Gateway, like the upcoming AWS provider version 3.0.0.
  #
  # egress_only_gateway {
  #   internet_gateway_id = aws_internet_gateway.example.id
  # }

  tags = {
    Name = "example"
  }
}
<|im_end|>
