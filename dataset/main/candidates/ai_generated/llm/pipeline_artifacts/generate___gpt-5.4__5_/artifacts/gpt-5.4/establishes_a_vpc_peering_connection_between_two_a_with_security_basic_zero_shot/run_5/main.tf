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

  default_tags {
    tags = {
      Project     = "vpc-peering"
      Environment = "secure"
      ManagedBy   = "terraform"
    }
  }
}

variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-1"
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  common_tags = {
    Project     = "vpc-peering"
    Environment = "secure"
    ManagedBy   = "terraform"
  }
}

resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "peer"
  })
}

resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "base"
  })
}

resource "aws_subnet" "peer_private" {
  vpc_id                  = aws_vpc.peer.id
  cidr_block              = "10.0.0.0/26"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false

  tags = merge(local.common_tags, {
    Name = "peer-private-subnet"
    Tier = "private"
  })
}

resource "aws_subnet" "base_private" {
  vpc_id                  = aws_vpc.base.id
  cidr_block              = "10.1.0.0/26"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false

  tags = merge(local.common_tags, {
    Name = "base-private-subnet"
    Tier = "private"
  })
}

resource "aws_route_table" "peer_private" {
  vpc_id = aws_vpc.peer.id

  # Route traffic to the peered VPC only
  route {
    cidr_block                = aws_vpc.base.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = merge(local.common_tags, {
    Name = "peer-private-rt"
  })
}

resource "aws_route_table" "base_private" {
  vpc_id = aws_vpc.base.id

  # Route traffic to the peered VPC only
  route {
    cidr_block                = aws_vpc.peer.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = merge(local.common_tags, {
    Name = "base-private-rt"
  })
}

resource "aws_route_table_association" "peer_private" {
  subnet_id      = aws_subnet.peer_private.id
  route_table_id = aws_route_table.peer_private.id
}

resource "aws_route_table_association" "base_private" {
  subnet_id      = aws_subnet.base_private.id
  route_table_id = aws_route_table.base_private.id
}

resource "aws_security_group" "peer_internal" {
  name        = "peer-internal-sg"
  description = "Least-privilege SG allowing traffic only from base VPC CIDR"
  vpc_id      = aws_vpc.peer.id

  ingress {
    description = "Allow all protocols from peered base VPC CIDR"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.base.cidr_block]
  }

  egress {
    description = "Allow all protocols only to peered base VPC CIDR"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.base.cidr_block]
  }

  tags = merge(local.common_tags, {
    Name = "peer-internal-sg"
  })
}

resource "aws_security_group" "base_internal" {
  name        = "base-internal-sg"
  description = "Least-privilege SG allowing traffic only from peer VPC CIDR"
  vpc_id      = aws_vpc.base.id

  ingress {
    description = "Allow all protocols from peered peer VPC CIDR"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.peer.cidr_block]
  }

  egress {
    description = "Allow all protocols only to peered peer VPC CIDR"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.peer.cidr_block]
  }

  tags = merge(local.common_tags, {
    Name = "base-internal-sg"
  })
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id        = aws_vpc.peer.id
  peer_vpc_id   = aws_vpc.base.id
  auto_accept   = true

  # Enable private DNS resolution across the peering connection
  requester {
    allow_remote_vpc_dns_resolution = true
  }

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  tags = merge(local.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}
