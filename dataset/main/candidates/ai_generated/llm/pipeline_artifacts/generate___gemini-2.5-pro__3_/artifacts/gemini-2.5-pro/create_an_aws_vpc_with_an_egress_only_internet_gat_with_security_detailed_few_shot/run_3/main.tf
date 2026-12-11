provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "secure_vpc" {
  cidr_block                   = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support           = true
  enable_dns_hostnames         = true

  tags = {
    Name      = "secure-vpc-with-egress-only-ig"
    ManagedBy = "Terraform"
  }
}

resource "aws_subnet" "private_egress_subnet" {
  vpc_id                          = aws_vpc.secure_vpc.id
  cidr_block                      = "10.0.1.0/24"
  ipv6_cidr_block                 = cidrsubnet(aws_vpc.secure_vpc.ipv6_cidr_block, 8, 1)
  assign_ipv6_address_on_creation = true

  # CKV_AWS_130, AVD-AWS-0164: Subnets should not have map_public_ip_on_launch set to true
  map_public_ip_on_launch = false

  tags = {
    Name      = "secure-private-egress-subnet"
    ManagedBy = "Terraform"
  }
}

resource "aws_egress_only_internet_gateway" "egress_only_ig" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name      = "secure-egress-only-ig"
    ManagedBy = "Terraform"
  }
}

resource "aws_route_table" "private_egress_rt" {
  vpc_id = aws_vpc.secure_vpc.id

  route {
    ipv6_cidr_block        = "::/0"
    egress_only_gateway_id = aws_egress_only_internet_gateway.egress_only_ig.id
  }

  tags = {
    Name      = "secure-private-egress-rt"
    ManagedBy = "Terraform"
  }
}

resource "aws_route_table_association" "private_subnet_association" {
  subnet_id      = aws_subnet.private_egress_subnet.id
  route_table_id = aws_route_table.private_egress_rt.id
}
