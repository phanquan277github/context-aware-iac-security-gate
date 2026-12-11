You can use the AWS provider's VPC peering resources to create this. The VPC peering connection will be configured in the base VPC and it's peer connection in the peer VPC.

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
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "peer_vpc_id" {
  description = "ID of the peer VPC"
  type        = string
}

variable "base_vpc_id" {
  description = "ID of the base VPC"
  type        = string
}

resource "aws_vpc_peering_connection" "pike" {
  provider = aws.peer

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = {
    pike = "permissions"
  }
}

resource "aws_vpc_peering_connection_accepter" "pike" {
  provider = aws.base
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id

  tags = {
    pike = "permissions"
  }
}

output "peering_connection_id" {
  description = "ID of the peering connection"
  value       = aws_vpc_peering_connection.pike.id
}

<|im_end|>
