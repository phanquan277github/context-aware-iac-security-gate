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
  description = "The AWS region to deploy the resources in."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "The name of the project, used for tagging resources."
  type        = string
  default     = "egress-only-demo"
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

variable "tags" {
  description = "A map of tags to apply to all resources."
  type        = map(string)
  default     = {}
}

locals {
  common_tags = merge(
    var.tags,
    {
      "Project"     = var.project_name
      "ManagedBy"   = "Terraform"
    }
  )
}

resource "aws_vpc" "main" {
  cidr_block                   = var.vpc_cidr_block
  assign_generated_ipv6_cidr_block = true
  enable_dns_support           = true
  enable_dns_hostnames         = true

  tags = merge(
    local.common_tags,
    {
      "Name" = "${var.project_name}-vpc"
    }
  )
}

resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.common_tags,
    {
      "Name" = "${var.project_name}-eigw"
    }
  )
}

resource "aws_subnet" "main" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.subnet_cidr_block
  ipv6_cidr_block         = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  assign_ipv6_address_on_creation = true

  tags = merge(
    local.common_tags,
    {
      "Name" = "${var.project_name}-subnet"
    }
  )
}

resource "aws_route_table" "main" {
  vpc_id = aws_vpc.main.id

  route {
    destination_ipv6_cidr_block = "::/0"
    egress_only_gateway_id      = aws_egress_only_internet_gateway.main.id
  }

  tags = merge(
    local.common_tags,
    {
      "Name" = "${var.project_name}-rt"
    }
  )
}

resource "aws_route_table_association" "main" {
  subnet_id      = aws_subnet.main.id
  route_table_id = aws_route_table.main.id
}

output "vpc_id" {
  description = "The ID of the created VPC."
  value       = aws_vpc.main.id
}

output "vpc_ipv4_cidr_block" {
  description = "The IPv4 CIDR block of the VPC."
  value       = aws_vpc.main.cidr_block
}

output "vpc_ipv6_cidr_block" {
  description = "The IPv6 CIDR block assigned to the VPC."
  value       = aws_vpc.main.ipv6_cidr_block
}

output "egress_only_internet_gateway_id" {
  description = "The ID of the Egress-Only Internet Gateway."
  value       = aws_egress_only_internet_gateway.main.id
}

output "subnet_id" {
  description = "The ID of the created subnet."
  value       = aws_subnet.main.id
}

output "subnet_ipv6_cidr_block" {
  description = "The IPv6 CIDR block of the subnet."
  value       = aws_subnet.main.ipv6_cidr_block
}

output "route_table_id" {
  description = "The ID of the route table with the egress-only route."
  value       = aws_route_table.main.id
}
