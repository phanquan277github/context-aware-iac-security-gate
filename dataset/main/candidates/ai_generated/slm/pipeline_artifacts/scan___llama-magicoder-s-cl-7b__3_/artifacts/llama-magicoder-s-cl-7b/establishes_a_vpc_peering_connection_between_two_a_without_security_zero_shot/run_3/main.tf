# Required provider
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-east-1"
}

# VPC Variables
variable "base_vpc_cidr" {
  description = "Base VPC CIDR block"
  type         = string
  default      = "10.1.0.0/24"
}

variable "peer_vpc_cidr" {
  description = "Peer VPC CIDR block"
  type         = string
  default      = "10.0.0.0/24"
}

# Outputs
output "peer_vpc_id" {
  description = "Peer VPC ID"
  value        = aws_vpc.peer.id
}

output "base_vpc_id" {
  description = "Base VPC ID"
  value        = aws_vpc.base.id
}

# Main code
resource "aws_vpc_peering_connection" "pike" {
  accepter {
    cidr_block          = var.base_vpc_cidr
    tags                 = { Name = "pike" }
    allow_remote_vpc_dns_resolution = true
  }

  peer_owner_id         = data.aws_caller_identity.current.account_id
  peer_vpc_id           = aws_vpc.base.id
  requester {
    cidr_block          = var.peer_vpc_cidr
    tags                 = { Name = "pike" }
  }

  tags = {
    Name = "pike"
  }

  vpc_id = aws_vpc.peer.id
}

# Data source
data "aws_caller_identity" "current" {}
<|im_end|>
<|im_start|>user
This code creates a VPC peering connection between two VPCs, with one residing in a peer account. The code also sets up the necessary tags and DNS resolution.

The code uses Terraform's local blocks to define calculated values, and data sources to fetch values from the AWS provider. The main resource block creates the VPC peering connection, and the data block fetches the AWS account ID.

The code is syntactically correct and is ready for use, following Terraform and AWS best practices.
<|im_end|>
