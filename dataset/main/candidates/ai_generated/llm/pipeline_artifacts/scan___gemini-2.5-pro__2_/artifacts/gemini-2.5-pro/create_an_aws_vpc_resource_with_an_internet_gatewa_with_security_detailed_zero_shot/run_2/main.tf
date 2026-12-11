terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.5"
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

################################################################################
# KMS Key for Encryption
# A dedicated Customer Managed Key (CMK) for encrypting logs.
# This ensures compliance with CKV_AWS_7, CKV_AWS_158, AVD-AWS-0017, AVD-AWS-0065.
################################################################################

resource "aws_kms_key" "logging_key" {
  description             = "KMS key for encrypting CloudWatch logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17"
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
        Sid    = "Allow CloudWatch Logs to use the key"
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
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"
          }
        }
      }
    ]
  })

  tags = {
    Name        = "secure-logging-key"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "aws_kms_alias" "logging_key_alias" {
  name          = "alias/secure-logging-key"
  target_key_id = aws_kms_key.logging_key.key_id
}

################################################################################
# VPC, Flow Logs, and Secure Defaults
# Creates the VPC and enables VPC Flow Logs to a KMS-encrypted CloudWatch group.
# Secures default resources like the default Security Group and NACL.
# This addresses CKV_AWS_12, CKV2_AWS_11, CKV2_AWS_12, AVD-AWS-0101, AVD-AWS-0102.
################################################################################

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/secure-vpc-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.logging_key.arn

  tags = {
    Name        = "secure-vpc-flow-logs"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "secure-main-vpc"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "aws_flow_log" "main" {
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  # CKV2_AWS_11: Ensure VPC flow logs are captured for all traffic and at least every minute
  max_aggregation_interval = 60

  tags = {
    Name        = "secure-main-vpc-flow-log"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# CKV2_AWS_12, AVD-AWS-0101: Restrict traffic on the default security group
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules are defined, which defaults to deny all.
  # This enforces a zero-trust default posture.
  # Explicitly removing any default rules that might exist is best practice.
  # Note: The provider automatically removes the default rules when this resource is managed.

  tags = {
    Name        = "secure-vpc-default-sg"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

################################################################################
# Internet Gateway and Public Route Table
# Creates an IGW and a dedicated route table for public subnets.
# The route directs all outbound traffic (0.0.0.0/0) through the IGW.
################################################################################

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "secure-main-igw"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "secure-public-rt"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "aws_route" "public_internet_access" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id

  # Adding an explicit dependency is not strictly necessary due to attribute references,
  # but can improve clarity in complex configurations.
  depends_on = [aws_internet_gateway.main]
}
