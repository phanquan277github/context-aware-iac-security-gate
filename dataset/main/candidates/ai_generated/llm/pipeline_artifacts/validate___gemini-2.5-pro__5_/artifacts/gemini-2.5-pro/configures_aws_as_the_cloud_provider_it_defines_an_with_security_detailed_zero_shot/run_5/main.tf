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
  region = "us-east-1"

  default_tags {
    tags = {
      ManagedBy   = "Terraform"
      Environment = "Production"
    }
  }
}

locals {
  # Naming convention for resources
  name_prefix = "secure-prod"
  region      = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

#------------------------------------------------------------------------------
# KMS Key for encrypting all logs and data
# CKV_AWS_35, CKV_AWS_145, AVD-AWS-0017, etc.
#------------------------------------------------------------------------------
resource "aws_kms_key" "logging" {
  description             = "KMS CMK for encrypting all logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "${local.name_prefix}-logging-key"
  }

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-key-policy-for-logging"
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "AllowVPCFlowLogs"
        Effect = "Allow"
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*",
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:${data.aws_partition.current.partition}:logs:${local.region}:${data.aws_caller_identity.current.account_id}:log-group:*"
          }
        }
      }
    ]
  })
}

resource "aws_kms_alias" "logging" {
  name          = "alias/${local.name_prefix}-logging-key"
  target_key_id = aws_kms_key.logging.key_id
}

#------------------------------------------------------------------------------
# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_158, AVD-AWS-0017
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${local.name_prefix}-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.logging.arn

  tags = {
    Name = "${local.name_prefix}-vpc-flow-logs-lg"
  }
}

#------------------------------------------------------------------------------
# VPC and associated logging/security resources
# CKV2_AWS_11, CKV2_AWS_12, AVD-AWS-0101, AVD-AWS-0102
#------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  instance_tenancy     = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

# IAM Role and Policy for VPC Flow Logs to write to CloudWatch
resource "aws_iam_role" "vpc_flow_logs" {
  name               = "${local.name_prefix}-vpc-flow-logs-role"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Action    = "sts:AssumeRole"
        Effect    = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })
  tags = {
    Name = "${local.name_prefix}-vpc-flow-logs-role"
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "${local.name_prefix}-vpc-flow-logs-policy"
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

# Enable VPC Flow Logs
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  max_aggregation_interval = 60

  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    hive_compatible_partitions = false
  }

  tags = {
    Name = "${local.name_prefix}-vpc-flow-log"
  }
}

# Secure the default security group by removing all rules
# CKV2_AWS_12
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules defined, effectively blocking all traffic
  # by default. This satisfies CKV2_AWS_12.
  # The default resource has an allow-all egress rule which is implicitly removed.

  tags = {
    Name = "${local.name_prefix}-default-sg"
  }
}

# A subnet is required to associate the Network ACL with
resource "aws_subnet" "main" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "${local.region}a"

  tags = {
    Name = "${local.name_prefix}-subnet"
  }
}

#------------------------------------------------------------------------------
# Network ACL and Rules as requested by the user
# CKV_AWS_232, AVD-AWS-0105
#------------------------------------------------------------------------------
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-main-nacl"
  }
}

# Ingress Rule: Allow TCP traffic from 10.3.0.0/18 on port 80
resource "aws_network_acl_rule" "ingress_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

# Egress Rule: Allow TCP traffic to 10.3.0.0/18 on port 443
resource "aws_network_acl_rule" "egress_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}

# Associate the custom Network ACL with our subnet
resource "aws_network_acl_association" "main" {
  network_acl_id = aws_network_acl.main.id
  subnet_id      = aws_subnet.main.id
}
