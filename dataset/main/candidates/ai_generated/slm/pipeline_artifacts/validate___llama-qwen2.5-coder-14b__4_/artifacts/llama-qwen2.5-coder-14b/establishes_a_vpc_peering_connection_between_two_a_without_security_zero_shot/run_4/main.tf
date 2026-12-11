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
  region = "us-west-2"  # Specify your desired AWS region
}

variable "vpc_peer_cidr_block" {
  description = "CIDR block for the peer VPC"
  type        = string
  default     = "10.0.0.0/24"
}

variable "vpc_base_cidr_block" {
  description = "CIDR block for the base VPC"
  type        = string
  default     = "10.1.0.0/24"
}

variable "vpc_tags" {
  description = "Tags to apply to both VPCs"
  type        = map(string)
  default     = {}
}

variable "peering_connection_tags" {
  description = "Tags to apply to the peering connection"
  type        = map(string)
  default     = { pike = "permissions" }
}

resource "aws_vpc" "peer" {
  cidr_block = var.vpc_peer_cidr_block
  tags       = var.vpc_tags
}

resource "aws_vpc" "base" {
  cidr_block = var.vpc_base_cidr_block
  tags       = var.vpc_tags
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true
  tags        = var.peering_connection_tags
}

output "peer_vpc_id" {
  description = "The ID of the peer VPC"
  value       = aws_vpc.peer.id
}

output "base_vpc_id" {
  description = "The ID of the base VPC"
  value       = aws_vpc.base.id
}

output "peering_connection_id" {
  description = "The ID of the peering connection"
  value       = aws_vpc_peering_connection.pike.id
}
