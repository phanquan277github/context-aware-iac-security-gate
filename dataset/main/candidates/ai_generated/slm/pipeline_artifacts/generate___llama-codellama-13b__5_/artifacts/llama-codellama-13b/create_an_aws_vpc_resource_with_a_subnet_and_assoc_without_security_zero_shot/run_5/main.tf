terraform {
  required_version = "1.5.0"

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

locals {
  vpc_id     = var.vpc_id
  subnet_id  = var.subnet_id
  subnet_cidr = var.subnet_cidr
}

resource "aws_network_acl" "public_subnet" {
  vpc_id     = local.vpc_id
  subnet_ids = [local.subnet_id]

  ingress {
    from_port   = 0
    to_port     = 0
    rule_no     = 100
    action      = "allow"
    protocol    = "all"
    cidr_block  = local.subnet_cidr
  }

  egress {
    from_port   = 0
    to_port     = 0
    rule_no     = 100
    action      = "allow"
    protocol    = "all"
    cidr_block  = local.subnet_cidr
  }

  tags = {
    Name = "public_subnet"
  }
}

resource "aws_network_acl_rule" "public_subnet" {
  network_acl_id = aws_network_acl.public_subnet.id

  egress {
    from_port   = 0
    to_port     = 0
    rule_no     = 100
    action      = "allow"
    protocol    = "all"
    cidr_block  = local.subnet_cidr
  }

  ingress {
    from_port   = 0
    to_port     = 0
    rule_no     = 100
    action      = "allow"
    protocol    = "all"
    cidr_block  = local.subnet_cidr
  }
}

output "subnet_id" {
  value = aws_network_acl.public_subnet.id
}

output "subnet_cidr" {
  value = aws_network_acl.public_subnet.cidr_block
}

output "subnet_name" {
  value = aws_network_acl.public_subnet.name
}
