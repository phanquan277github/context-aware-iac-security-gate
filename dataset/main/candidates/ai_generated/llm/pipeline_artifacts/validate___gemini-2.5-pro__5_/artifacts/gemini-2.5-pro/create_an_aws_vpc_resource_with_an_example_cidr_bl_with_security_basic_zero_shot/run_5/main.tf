terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# KMS Customer-Managed Key for encrypting VPC Flow Logs
resource "aws_kms_key" "vpc_flow_logs" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  # Security control: Enforce key policy with least privilege
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "key-default-1"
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
      # Security control: Allow CloudWatch logs service to use the key for encryption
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
            "kms:EncryptionContext:aws:logs:log-group-name" = "/aws/vpc/flow-logs/${aws_vpc.main.id}"
          }
        }
      }
    ]
  })

  tags = {
    Name        = "vpc-flow-logs-key"
    Environment = "example"
    ManagedBy   = "Terraform"
  }
}

resource "aws_kms_alias" "vpc_flow_logs" {
  name          = "alias/vpc-flow-logs-key"
  target_key_id = aws_kms_key.vpc_flow_logs.key_id
}

# CloudWatch Log Group for storing VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name = "/aws/vpc/flow-logs/${aws_vpc.main.id}"

  # Security control: Encrypt log data at rest using a customer-managed KMS key
  kms_key_id = aws_kms_key.vpc_flow_logs.arn

  # Security control: Set a retention policy for logs
  retention_in_days = 90

  tags = {
    Name        = "vpc-flow-logs-group"
    Environment = "example"
    ManagedBy   = "Terraform"
  }
}

# IAM Role for VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "vpc_flow_logs" {
  name = "vpc-flow-logs-role"

  # Security control: Trust policy allows only the VPC Flow Logs service to assume this role
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })

  tags = {
    Name        = "vpc-flow-logs-role"
    Environment = "example"
    ManagedBy   = "Terraform"
  }
}

# IAM Policy attached to the role for VPC Flow Logs
resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

  # Security control: Least-privilege policy for publishing logs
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
        Resource = "*" # Resource must be "*" for these specific actions as per AWS documentation
      },
    ]
  })
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Main VPC Resource
resource "aws_vpc" "main" {
  # Example CIDR block for IPv4
  cidr_block = "10.0.0.0/16"

  # Request an Amazon-provided IPv6 CIDR block as requested
  assign_generated_ipv6_cidr_block = true

  # DNS settings are important for many AWS services
  enable_dns_support   = true
  enable_dns_hostnames = true

  instance_tenancy = "default"

  tags = {
    Name        = "example-vpc"
    Environment = "example"
    ManagedBy   = "Terraform"
  }
}

# VPC Flow Log to capture IP traffic information
resource "aws_flow_log" "main" {
  # Security control: Enable logging for all traffic (accepted and rejected)
  traffic_type = "ALL"

  # Security control: Send logs to the encrypted CloudWatch Log Group
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  vpc_id               = aws_vpc.main.id

  # Using a more detailed log format for better analysis
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  tags = {
    Name        = "example-vpc-flow-log"
    Environment = "example"
    ManagedBy   = "Terraform"
  }

  depends_on = [
    aws_iam_role_policy.vpc_flow_logs,
  ]
}
