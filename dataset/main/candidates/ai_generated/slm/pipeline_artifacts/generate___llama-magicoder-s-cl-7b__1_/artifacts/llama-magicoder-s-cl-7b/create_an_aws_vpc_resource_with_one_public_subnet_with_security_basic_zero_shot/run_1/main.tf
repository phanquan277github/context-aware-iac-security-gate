resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "example"
  }
}

resource "aws_subnet" "public" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"

  # Public subnets should have map public block to false
  map_public_ip_on_launch = false

  # Place subnets in private or public subnets based on your application needs
  availability_zone = "us-west-2a"

  tags = {
    Name = "example_public"
  }
}

resource "aws_subnet" "private" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.2.0/24"

  # Private subnets should have map public block to true
  map_public_ip_on_launch = true

  # Place subnets in private or public subnets based on your application needs
  availability_zone = "us-west-2a"

  tags = {
    Name = "example_private"
  }
}
<|im_end|>
