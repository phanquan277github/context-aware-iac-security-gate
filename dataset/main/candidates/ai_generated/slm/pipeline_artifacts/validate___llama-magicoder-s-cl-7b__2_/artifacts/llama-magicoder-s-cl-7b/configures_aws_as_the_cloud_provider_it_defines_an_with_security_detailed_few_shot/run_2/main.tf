# provider configuration
provider "aws" {
  region = "us-west-2"
}

# VPC creation
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  # Enable public subnet to access internet
  enable_dns_support   = true
  enable_dns_hostnames = true

  # Attach IAM policy
  # ...
}

# Network ACL
resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = aws_subnet.private.*.id

  ingress {
    rule_no    = 100
    action      = "allow"
    cidr_block  = "0.0.0.0/0"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
  }

  egress {
    rule_no    = 100
    action      = "allow"
    cidr_block  = "0.0.0.0/0"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
  }
}
<|im_end|>
The Terraform code provided above sets up a VPC with a specific CIDR block and a Network Access Control List that allows incoming and outgoing HTTP traffic.
