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
  region = "us-west-2"  # Configure your desired AWS region
}

variable "vpc_peer_name" {
  type        = string
  description = "Name of the peer VPC"
  default     = "peer"
}

variable "vpc_peer_cidr_block" {
  type        = string
  description = "CIDR block for the peer VPC"
  default     = "10.0.0.0/24"
}

variable "vpc_base_name" {
  type        = string
  description = "Name of the base VPC"
  default     = "base"
}

variable "vpc_base_cidr_block" {
  type        = string
  description = "CIDR block for the base VPC"
  default     = "10.1.0.0/24"
}

variable "vpc_peer_tags" {
  type        = map(string)
  description = "Tags for the peer VPC"
  default     = {}
}

variable "vpc_base_tags" {
  type        = map(string)
  description = "Tags for the base VPC"
  default     = {}
}

variable "peering_connection_name" {
  type        = string
  description = "Name of the VPC peering connection"
  default     = "pike"
}

variable "peering_connection_tags" {
  type        = map(string)
  description = "Tags for the VPC peering connection"
  default     = { pike = "permissions" }
}

resource "aws_vpc" "peer" {
  cidr_block = var.vpc_peer_cidr_block
  tags       = var.vpc_peer_tags
}

resource "aws_vpc" "base" {
  cidr_block = var.vpc_base_cidr_block
  tags       = var.vpc_base_tags
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true
  tags        = var.peering_connection_tags
}

output "vpc_peer_id" {
  description = "ID of the peer VPC"
  value       = aws_vpc.peer.id
}

output "vpc_base_id" {
  description = "ID of the base VPC"
  value       = aws_vpc.base.id
}

output "peering_connection_id" {
  description = "ID of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.id
}
