# Generate AWS VPC Terraform code

provider "aws" {
  version = ">= 5.0"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "Example VPC"
  }
}

output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.example.id
}
<|im_end|>
