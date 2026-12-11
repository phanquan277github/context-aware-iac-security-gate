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
    tags = var.common_tags
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

resource "aws_kms_key" "vpc_flow_logs" {
  description             = "KMS key for VPC Flow Logs encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowAccountRootFullAccess"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action = [
          "kms:CancelKeyDeletion",
          "kms:Create*",
          "kms:Delete*",
          "kms:Describe*",
          "kms:Disable*",
          "kms:Enable*",
          "kms:Get*",
          "kms:List*",
          "kms:Put*",
          "kms:Revoke*",
          "kms:ScheduleKeyDeletion",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:Update*"
        ]
        Resource = aws_kms_key.vpc_flow_logs.arn
      },
      {
        Sid    = "AllowCloudWatchLogsUseOfKey"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey",
          "kms:Encrypt",
          "kms:GenerateDataKey*",
          "kms:ReEncrypt*"
        ]
        Resource = aws_kms_key.vpc_flow_logs.arn
        Condition = {
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:arn" = aws_cloudwatch_log_group.vpc_flow_logs.arn
          }
        }
      }
    ]
  })

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-logs-kms"
    }
  )
}

resource "aws_kms_alias" "vpc_flow_logs" {
  name          = "alias/${var.environment}-vpc-flow-logs"
  target_key_id = aws_kms_key.vpc_flow_logs.key_id
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${var.environment}/flow-logs"
  retention_in_days = var.flow_logs_retention_in_days
  kms_key_id        = aws_kms_key.vpc_flow_logs.arn

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-logs"
    }
  )
}

resource "aws_iam_role" "vpc_flow_logs" {
  name = "${var.environment}-vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-logs-role"
    }
  )
}

resource "aws_iam_policy" "vpc_flow_logs" {
  name        = "${var.environment}-vpc-flow-logs-policy"
  description = "Least-privilege policy for VPC Flow Logs delivery to CloudWatch Logs"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowWriteToSpecificLogGroup"
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      },
      {
        Sid    = "AllowDescribeLogGroups"
        Effect = "Allow"
        Action = [
          "logs:DescribeLogGroups"
        ]
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      },
      {
        Sid    = "AllowDescribeLogStreams"
        Effect = "Allow"
        Action = [
          "logs:DescribeLogStreams"
        ]
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      }
    ]
  })

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-logs-policy"
    }
  )
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs" {
  role       = aws_iam_role.vpc_flow_logs.name
  policy_arn = aws_iam_policy.vpc_flow_logs.arn
}

resource "aws_vpc" "secure_vpc" {
  cidr_block                           = var.vpc_cidr
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  instance_tenancy                     = "default"
  assign_generated_ipv6_cidr_block     = false
  enable_network_address_usage_metrics = true

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc"
    }
  )
}

resource "aws_subnet" "private_subnet" {
  vpc_id                              = aws_vpc.secure_vpc.id
  cidr_block                          = var.subnet_cidr
  availability_zone                   = var.availability_zone
  map_public_ip_on_launch             = false
  private_dns_hostname_type_on_launch = "ip-name"
  enable_resource_name_dns_a_record_on_launch    = false
  enable_resource_name_dns_aaaa_record_on_launch = false

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-subnet"
      Tier = "private"
    }
  )
}

resource "aws_network_acl" "private_nacl" {
  vpc_id     = aws_vpc.secure_vpc.id
  subnet_ids = [aws_subnet.private_subnet.id]

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-nacl"
    }
  )
}

resource "aws_network_acl_rule" "ingress_https_internal" {
  network_acl_id = aws_network_acl.private_nacl.id
  egress         = false
  rule_number    = 100
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.allowed_ingress_cidr
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "ingress_ephemeral_return" {
  network_acl_id = aws_network_acl.private_nacl.id
  egress         = false
  rule_number    = 110
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.allowed_egress_cidr
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "egress_https" {
  network_acl_id = aws_network_acl.private_nacl.id
  egress         = true
  rule_number    = 100
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.allowed_egress_cidr
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "egress_ephemeral_internal" {
  network_acl_id = aws_network_acl.private_nacl.id
  egress         = true
  rule_number    = 110
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.allowed_ingress_cidr
  from_port      = 1024
  to_port        = 65535
}

resource "aws_flow_log" "vpc" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.secure_vpc.id
  max_aggregation_interval = 60

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-log"
    }
  )
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
}

variable "environment" {
  description = "Environment name used for resource naming"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "subnet_cidr" {
  description = "CIDR block for the private subnet"
  type        = string
}

variable "availability_zone" {
  description = "Availability zone for the subnet"
  type        = string
}

variable "allowed_ingress_cidr" {
  description = "Trusted CIDR allowed to initiate inbound HTTPS traffic"
  type        = string
}

variable "allowed_egress_cidr" {
  description = "Trusted CIDR allowed as outbound destination"
  type        = string
}

variable "flow_logs_retention_in_days" {
  description = "Retention period for VPC Flow Logs"
  type        = number
  default     = 90
}

variable "common_tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
}
