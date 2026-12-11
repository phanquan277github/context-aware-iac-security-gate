resource "aws_vpc" "secure_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  # Attach Egress-Only Internet Gateway
  # Currently, there is no support for creating this as a standalone resource
  # You might need to create it as part of the VPC or modify the VPC after its creation
  # For now, it is recommended to manually create it or attach it to the VPC after its creation.
  # You can manually attach it using AWS console.
  # resource "aws_egress_only_internet_gateway" "egress_only_igw" {
  #   vpc_id = aws_vpc.secure_vpc.id
  # }
}
