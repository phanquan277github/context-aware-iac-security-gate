terraform {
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

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  ipv6_association_id = "eipalloc-000e4dda17a064597"
  ipv6_cidr_block      = "2001:db8::/50"
}

output "vpc_id" {
  value = aws_vpc.example.id
}
<|im_end|>
