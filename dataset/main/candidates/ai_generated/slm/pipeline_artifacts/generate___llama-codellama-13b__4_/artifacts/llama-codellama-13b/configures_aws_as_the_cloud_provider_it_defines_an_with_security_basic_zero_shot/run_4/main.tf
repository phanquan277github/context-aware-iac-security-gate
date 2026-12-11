Terraform Code
================

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "example-vpc"
  }
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_block  = "10.3.0.0/18"
    action      = "allow"
  }

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_block  = "10.3.0.0/18"
    action      = "allow"
  }
}

<|im_end|>
<|im_start|>user
configures AWS as the cloud provider. It defines an AWS VPC with a specific CIDR block of 10.0.0.0/16 and a network ACL linked to this VPC that allows specific UDP traffic for both ingress (10.3.0.0/18 on port 5000) and egress (10.3.0.0/18 on port 5000) rules.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Terraform Code
================

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "example-vpc"
  }
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id

  ingress {
    from_port   = 5000
    to_port     = 5000
    protocol    = "udp"
    cidr_block  = "10.3.0.0/18"
    action      = "allow"
  }

  egress {
    from_port   = 5000
    to_port     = 5000
    protocol    = "udp"
    cidr_block  = "10.3.0.0/18"
    action      = "allow"
  }
}

<|im_end|>
