resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

output "vpc_id" {
  value       = aws_vpc.main.id
  description = "VPC ID"
}

output "vpc_arn" {
  value       = aws_vpc.main.arn
  description = "VPC ARN"
}

output "vpc_cidr_block" {
  value       = aws_vpc.main.cidr_block
  description = "VPC CIDR block"
}

output "egress_only_internet_gateway_id" {
  value       = aws_egress_only_internet_gateway.main.id
  description = "Egress-Only Internet Gateway ID"
}

output "egress_only_internet_gateway_arn" {
  value       = aws_egress_only_internet_gateway.main.arn
  description = "Egress-Only Internet Gateway ARN"
}
<|im_end|>
