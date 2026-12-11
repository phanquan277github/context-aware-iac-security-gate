aws provider configuration not specified
<|im_end|>
<|im_start|>assistant
provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  ipv6_cidr_block = "2001:db8::/128"
}

output "example_vpc_id" {
  value = aws_vpc.example.id
}

output "example_vpc_arn" {
  value = aws_vpc.example.arn
}
<|im_end|>
