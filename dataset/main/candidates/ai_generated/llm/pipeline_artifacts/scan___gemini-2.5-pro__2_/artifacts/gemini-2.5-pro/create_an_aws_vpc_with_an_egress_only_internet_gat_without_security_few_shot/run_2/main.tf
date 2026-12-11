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
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  description = "The IPv4 CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_block" {
  description = "The IPv4 CIDR block for the subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "project_name" {
  description = "Name of the project to use in resource tags."
  type        = string
  default     = "egress-only-demo"
}

# Egress-Only Internet Gateways require an IPv6 CIDR block associated with the VPC.
resource "aws_vpc" "main" {
  cidr_block                   = var.vpc_cidr_block
  assign_generated_ipv6_cidr_block = true
  enable_dns_support           = true
  enable_dns_hostnames         = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# Create a subnet within the VPC. Instances in this subnet will get IPv6 addresses.
resource "aws_subnet" "main" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.subnet_cidr_block
  ipv6_cidr_block         = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  assign_ipv6_address_on_creation = true
  availability_zone       = data.aws_availability_zones.available.names[0]

  tags = {
    Name = "${var.project_name}-subnet"
  }
}

# The Egress-Only Internet Gateway allows outbound-only communication over IPv6.
resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-eigw"
  }
}

# A route table is needed to direct IPv6 traffic to the Egress-Only IG.
resource "aws_route_table" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-rt"
  }
}

# Route for all outbound IPv6 traffic (::/0) to the Egress-Only Internet Gateway.
resource "aws_route" "egress_only" {
  route_table_id              = aws_route_table.main.id
  destination_ipv6_cidr_block = "::/0"
  egress_only_gateway_id      = aws_egress_only_internet_gateway.main.id
}

# Associate the route table with the subnet.
resource "aws_route_table_association" "main" {
  subnet_id      = aws_subnet.main.id
  route_table_id = aws_route_table.main.id
}

data "aws_availability_zones" "available" {
  state = "available"
}

output "vpc_id" {
  description = "The ID of the VPC."
  value       = aws_vpc.main.id
}

output "subnet_id" {
  description = "The ID of the subnet."
  value       = aws_subnet.main.id
}

output "egress_only_internet_gateway_id" {
  description = "The ID of the Egress-Only Internet Gateway."
  value       = aws_egress_only_internet_gateway.main.id
}

output "vpc_ipv6_cidr_block" {
  description = "The IPv6 CIDR block assigned to the VPC."
  value       = aws_vpc.main.ipv6_cidr_block
}
