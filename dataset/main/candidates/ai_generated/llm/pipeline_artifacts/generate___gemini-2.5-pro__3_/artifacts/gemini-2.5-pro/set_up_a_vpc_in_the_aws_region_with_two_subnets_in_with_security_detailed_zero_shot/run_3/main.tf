terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.30.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

locals {
  project_name = "secure-db-vpc"
  tags = {
    Project     = local.project_name
    ManagedBy   = "Terraform"
    Environment = "Production"
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_caller_identity" "current" {}

#------------------------------------------------------------------------------
# KMS Key for VPC Flow Logs and other services
#------------------------------------------------------------------------------
resource "aws_kms_key" "vpc_flow_logs" {
  description             = "KMS CMK for VPC Flow Log encryption"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags                    = local.tags
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-key-policy"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow Logs Service to use the key"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"
          }
        }
      }
    ]
  })
}

#------------------------------------------------------------------------------
# VPC and Networking
#------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-vpc"
    }
  )
}

resource "aws_subnet" "primary" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-subnet-primary"
    }
  )
}

resource "aws_subnet" "secondary" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = false

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-subnet-secondary"
    }
  )
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-igw"
    }
  )
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-public-rt"
    }
  )
}

resource "aws_route_table_association" "primary" {
  subnet_id      = aws_subnet.primary.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "secondary" {
  subnet_id      = aws_subnet.secondary.id
  route_table_id = aws_route_table.public.id
}

#------------------------------------------------------------------------------
# Security Groups
#------------------------------------------------------------------------------

resource "aws_security_group" "database_access" {
  name        = "${local.project_name}-db-access-sg"
  description = "Security group for database access. Ingress rules must be added with specific source CIDRs or security groups."
  vpc_id      = aws_vpc.main.id

  # Per CKV_AWS_24, CKV_AWS_260, CKV_AWS_261 and AVD-AWS-0107, ingress from 0.0.0.0/0 for database ports is prohibited.
  # Add specific and secure ingress rules here as needed, for example:
  # ingress {
  #   from_port       = 3306
  #   to_port         = 3306
  #   protocol        = "tcp"
  #   security_groups = [aws_security_group.app_tier.id]
  # }
  # ingress {
  #   from_port       = 5432
  #   to_port         = 5432
  #   protocol        = "tcp"
  #   cidr_blocks     = ["1.2.3.4/32"] # Bastion host IP
  # }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-db-access-sg"
    }
  )
}

# CKV2_AWS_12: Ensure the default security group of every VPC restricts all traffic
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  # Terraform will remove the default rules by defining empty blocks.
  ingress = []
  egress  = []

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-default-sg-lockdown"
    }
  )
}

#------------------------------------------------------------------------------
# RDS Subnet Group
#------------------------------------------------------------------------------

resource "aws_db_subnet_group" "main" {
  name       = "${local.project_name}-db-subnet-group"
  subnet_ids = [aws_subnet.primary.id, aws_subnet.secondary.id]

  tags = merge(
    local.tags,
    {
      Name = "${local.project_name}-db-subnet-group"
    }
  )
}

#------------------------------------------------------------------------------
# VPC Flow Logs (CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102)
#------------------------------------------------------------------------------

data "aws_region" "current" {}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${local.project_name}-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.vpc_flow_logs.arn
  tags              = local.tags
}

resource "aws_iam_role" "vpc_flow_logs" {
  name = "${local.project_name}-flow-logs-role"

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

  tags = local.tags
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "${local.project_name}-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      },
    ]
  })
}

resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  tags                 = local.tags

  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    hive_compatible_partitions = false
  }
}
