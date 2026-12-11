resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "main"
  }
}

resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main"
  }
}

provider "aws" {
  region = "us-west-2"
}
<|im_end|>

This configuration will create an AWS VPC with the specified CIDR block and then create an Egress-Only Internet Gateway. It also includes the provider configuration for AWS.

Please note that you will need to replace `"us-west-2"` with your desired AWS region and `"10.0.0.0/16"` with your desired VPC CIDR. You may also need to adjust the tags to match your environment.
