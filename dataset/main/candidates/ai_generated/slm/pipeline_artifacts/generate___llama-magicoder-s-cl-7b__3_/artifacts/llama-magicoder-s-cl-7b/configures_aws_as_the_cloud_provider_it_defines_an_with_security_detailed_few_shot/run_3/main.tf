# Configure the AWS provider
provider "aws" {
  region = "us-west-2"
}

# Create a new VPC
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "main"
  }
}

# Create a new subnet inside the VPC
resource "aws_subnet" "web" {
  vpc_id     = aws_vpc.main.id
  cidr_block = "10.0.1.0/24"
}
<|im_end|>
<|im_start|>user
# Define the network ACL rules
resource "aws_network_acl" "public" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.web.id]
}

resource "aws_network_acl_rule" "allow_ssh" {
  network_acl_id = aws_network_acl.public.id
  rule_number    = 1
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 22
  to_port        = 22
}
<|im_end|>

# Generate a random string and use it to name the resources
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# Configure the AWS provider
provider "aws" {
  region = "us-west-2"
}

# Create a new VPC
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "main"
  }
}

# Create a new subnet inside the VPC
resource "aws_subnet" "web" {
  vpc_id     = aws_vpc.main.id
  cidr_block = "10.0.1.0/24"
}

# Define the network ACL rules
resource "aws_network_acl" "public" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.web.id]
}

resource "aws_network_acl_rule" "allow_ssh" {
  network_acl_id = aws_network_acl.public.id
  rule_number    = 1
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 22
  to_port        = 22
}

# Generate a random string and use it to name the resources
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}
```
