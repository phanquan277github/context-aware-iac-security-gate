terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-west-2"
}

variable "vpc_cidr_block" {
  description = "The range of IP addresses for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_block" {
  description = "The range of IP addresses for the subnet"
  type        = string
  default     = "10.0.1.0/24"
}

resource "aws_vpc" "example" {
  cidr_block = var.vpc_cidr_block

  tags = {
    Name = "example_vpc"
  }
}

resource "aws_subnet" "example" {
  vpc_id            = aws_vpc.example.id
  cidr_block        = var.subnet_cidr_block
  availability_zone = "us-west-2a"

  tags = {
    Name = "example_subnet"
  }
}

resource "aws_network_acl" "egress" {
  vpc_id = aws_vpc.example.id
  egress {
    protocol    = "all"
    action      = "allow"
    rule_no     = 1
    cidr_block  = "0.0.0.0/0"
    from_port   = 0
    to_port     = 0
  }

  tags = {
    Name = "example_network_acl_egress"
  }
}

resource "aws_network_acl" "ingress" {
  vpc_id = aws_vpc.example.id
  ingress {
    protocol    = "all"
    action      = "allow"
    rule_no     = 1
    cidr_block  = "0.0.0.0/0"
    from_port   = 0
    to_port     = 0
  }

  tags = {
    Name = "example_network_acl_ingress"
  }
}

resource "aws_subnet_network_acl_association" "example" {
  subnet_id      = aws_subnet.example.id
  network_acl_id = aws_network_acl.egress.id
}

output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.example.id
}

output "subnet_id" {
  description = "The ID of the subnet"
  value       = aws_subnet.example.id
}

output "network_acl_ids" {
  description = "The IDs of the network ACLs"
  value       = [aws_network_acl.egress.id, aws_network_acl.ingress.id]
}

output "subnet_network_acl_association_id" {
  description = "The ID of the subnet network ACL association"
  value       = aws_subnet_network_acl_association.example.id
}
