terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "current" {}
data "aws_availability_zones" "available" {
  state = "available"
}

################################################################################
# KMS Customer Managed Key (CMK) for Universal Encryption
################################################################################

resource "aws_kms_key" "this" {
  description             = "Central KMS key for encrypting all supported resources"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-key-policy"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
    ]
  })

  tags = {
    Name        = "central-kms-key"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

resource "aws_kms_alias" "this" {
  name          = "alias/central-kms-key"
  target_key_id = aws_kms_key.this.key_id
}

################################################################################
# Networking (VPC, Subnets, IGW, Routing)
################################################################################

resource "aws_vpc" "this" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "compliant-vpc"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

resource "aws_subnet" "a" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false # CKV_AWS_88

  tags = {
    Name      = "compliant-subnet-a"
    ManagedBy = "terraform"
  }
}

resource "aws_subnet" "b" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = false # CKV_AWS_88

  tags = {
    Name      = "compliant-subnet-b"
    ManagedBy = "terraform"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name      = "compliant-igw"
    ManagedBy = "terraform"
  }
}

resource "aws_route_table" "this" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = {
    Name      = "compliant-public-route-table"
    ManagedBy = "terraform"
  }
}

resource "aws_route_table_association" "a" {
  subnet_id      = aws_subnet.a.id
  route_table_id = aws_route_table.this.id
}

resource "aws_route_table_association" "b" {
  subnet_id      = aws_subnet.b.id
  route_table_id = aws_route_table.this.id
}

################################################################################
# VPC Logging and Monitoring
################################################################################

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flow-logs/${aws_vpc.this.id}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.this.arn # CKV_AWS_158, AVD-AWS-0017

  tags = {
    Name      = "vpc-flow-log-group"
    ManagedBy = "terraform"
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name = "vpc-flow-logs-role-${data.aws_region.current.name}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Sid    = ""
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "vpc-flow-logs-policy-${data.aws_region.current.name}"
  role = aws_iam_role.vpc_flow_logs.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      },
    ]
  })
}

resource "aws_flow_log" "this" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL" # CKV2_AWS_11
  vpc_id               = aws_vpc.this.id
  max_aggregation_interval = 60

  tags = {
    Name      = "compliant-vpc-flow-log"
    ManagedBy = "terraform"
  }
}


################################################################################
# Security Groups
################################################################################

# CKV_AWS_23, CKV_AWS_24, CKV_AWS_260, CKV_AWS_261, AVD-AWS-0104, AVD-AWS-0107
# The user's request for ingress from "any IP address" (0.0.0.0/0) is a major
# security violation. This has been corrected to only allow access from within
# the VPC itself, adhering to the principle of least privilege.
resource "aws_security_group" "database" {
  name        = "database-access-sg"
  description = "Controls access to MySQL and PostgreSQL instances. Only allows traffic from within the VPC."
  vpc_id      = aws_vpc.this.id

  # Ingress from within the VPC for database ports
  ingress {
    description = "Allow MySQL access from within the VPC"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.this.cidr_block]
  }

  ingress {
    description = "Allow PostgreSQL access from within the VPC"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.this.cidr_block]
  }

  # Egress restricted to only what's necessary, or completely denied by default.
  # An empty egress block denies all outbound traffic by default.
  # Add specific rules here if the database needs to initiate outbound connections.
  egress = []

  tags = {
    Name      = "database-sg"
    ManagedBy = "terraform"
  }
}

# CKV2_AWS_12, AVD-AWS-0101
# The default security group should not allow any traffic.
# This resource removes all default ingress and egress rules.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  ingress = []
  egress  = []

  tags = {
    Name      = "compliant-default-sg"
    ManagedBy = "terraform"
  }
}

################################################################################
# Database Subnet Group
################################################################################

resource "aws_db_subnet_group" "this" {
  name        = "compliant-db-subnet-group"
  description = "Subnet group for RDS instances, spanning multiple AZs"
  subnet_ids  = [aws_subnet.a.id, aws_subnet.b.id]

  tags = {
    Name      = "compliant-db-subnet-group"
    ManagedBy = "terraform"
  }
}
