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
  region = "us-east-1"
}

variable "cidr_block" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}

variable "egress_cidr_block" {
  description = "Egress CIDR block"
  type        = string
  default     = "10.3.0.0/18"
}

variable "ingress_cidr_block" {
  description = "Ingress CIDR block"
  type        = string
  default     = "10.3.0.0/18"
}

resource "aws_vpc" "main" {
  cidr_block = var.cidr_block

  tags = {
    Name = "main"
  }
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  ingress {
    cidr_block        = var.ingress_cidr_block
    protocol          = "tcp"
    from_port         = 80
    to_port           = 80
    rule_number       = 100
    action            = "allow"
    from_port         = 443
    to_port           = 443
    rule_number       = 101
    action            = "allow"
  }

  tags = {
    Name = "main"
  }
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}
