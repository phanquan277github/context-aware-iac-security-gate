Use AWS provider version 5.0 and higher.

Use terraform block with required_providers block.

Use provider "aws" block with region configuration.

Use variables for configurable values with appropriate types and descriptions.

Use locals for computed values or repeated expressions when appropriate.

Reference resources using proper interpolation syntax.

Use current AWS provider resource names and argument syntax.

Apply appropriate default values where sensible.

Use data sources when referencing existing resources.

Include depends_on only when implicit dependencies are insufficient.

Use for_each or count for creating multiple similar resources when applicable.

Include outputs for important resource attributes.

Apply consistent formatting and indentation (2 spaces).

Use meaningful resource names following snake_case convention.

Include descriptions for variables and outputs.

Use modern Terraform syntax and conventions.
<|im_end|>
<|im_start|>output
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

variable "peer_cidr" {
  description = "The IPv4 address range of the peer VPC in CIDR notation"
  type        = string
  default     = "10.0.0.0/24"
}

variable "base_cidr" {
  description = "The IPv4 address range of the base VPC in CIDR notation"
  type        = string
  default     = "10.1.0.0/24"
}

variable "peer_vpc_id" {
  description = "The ID of the peer VPC"
  type        = string
}

variable "base_vpc_id" {
  description = "The ID of the base VPC"
  type        = string
}

variable "peering_connection_name" {
  description = "The name of the VPC peering connection"
  type        = string
  default     = "pike"
}

variable "peering_connection_tag" {
  description = "The tag of the VPC peering connection"
  type        = string
  default     = "permissions"
}

locals {
  peer_cidr_block = "${cidrsubnet(var.peer_cidr, 2, 0)}"
  base_cidr_block = "${cidrsubnet(var.base_cidr, 2, 0)}"
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = var.peer_vpc_id
  peer_vpc_id = var.base_vpc_id
  peer_owner_id = data.aws_caller_identity.current.account_id
  auto_accept = true
  tags = {
    Name = var.peering_connection_name
    pike = var.peering_connection_tag
  }
}

resource "aws_route" "pike" {
  route_table_id = aws_vpc.peer.main_route_table_id
  destination_cidr_block = local.base_cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

output "peering_connection_id" {
  value = aws_vpc_peering_connection.pike.id
}

output "peering_connection_name" {
  value = var.peering_connection_name
}

output "peering_connection_tag" {
  value = var.peering_connection_tag
}

output "peer_vpc_id" {
  value = var.peer_vpc_id
}

output "base_vpc_id" {
  value = var.base_vpc_id
}
<|im_end|>
