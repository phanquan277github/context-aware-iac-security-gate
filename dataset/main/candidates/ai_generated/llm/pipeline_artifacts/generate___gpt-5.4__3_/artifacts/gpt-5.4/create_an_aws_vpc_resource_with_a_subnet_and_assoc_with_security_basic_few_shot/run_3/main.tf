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
}

variable "environment" {
  description = "Environment name used for tagging and naming"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "private_subnet_cidr" {
  description = "CIDR block for the private subnet"
  type        = string
}

variable "private_subnet_az" {
  description = "Availability Zone for the private subnet"
  type        = string
}

variable "allowed_ingress_cidr" {
  description = "CIDR block allowed to access the subnet over HTTPS"
  type        = string
}

variable "allowed_egress_cidr" {
  description = "CIDR block allowed as an egress destination over HTTPS"
  type        = string
}

variable "flow_logs_retention_in_days" {
  description = "Retention for VPC Flow Logs"
  type        = number
  default     = 90
}

variable "common_tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default     = {}
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

resource "aws_kms_key" "flow_logs" {
  description             = "${var.environment} VPC Flow Logs KMS key"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EnableRootPermissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action = [
          "kms:CreateAlias",
          "kms:CreateGrant",
          "kms:Decrypt",
          "kms:DescribeKey",
          "kms:EnableKeyRotation",
          "kms:Encrypt",
          "kms:GenerateDataKey",
          "kms:GetKeyPolicy",
          "kms:GetKeyRotationStatus",
          "kms:ListAliases",
          "kms:ListGrants",
          "kms:PutKeyPolicy",
          "kms:ReEncryptFrom",
          "kms:ReEncryptTo",
          "kms:RetireGrant",
          "kms:RevokeGrant",
          "kms:ScheduleKeyDeletion",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:UpdateKeyDescription"
        ]
        Resource = "*"
      },
      {
        Sid    = "AllowCloudWatchLogsUseOfTheKey"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey",
          "kms:Encrypt",
          "kms:GenerateDataKey",
          "kms:ReEncryptFrom",
          "kms:ReEncryptTo"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name = "${var.environment}-flow-logs-kms-key"
  })
}

resource "aws_kms_alias" "flow_logs" {
  name          = "alias/${var.environment}-flow-logs"
  target_key_id = aws_kms_key.flow_logs.key_id
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${var.environment}/flow-logs"
  retention_in_days = var.flow_logs_retention_in_days
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs"
  })
}

resource "aws_iam_role" "vpc_flow_logs" {
  name = "${var.environment}-vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowVPCAssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs-role"
  })
}

resource "aws_iam_policy" "vpc_flow_logs" {
  name        = "${var.environment}-vpc-flow-logs-policy"
  description = "Least-privilege policy for publishing VPC Flow Logs to CloudWatch Logs"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "WriteFlowLogsToSpecificLogGroup"
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      },
      {
        Sid    = "DescribeSpecificLogGroup"
        Effect = "Allow"
        Action = [
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs" {
  role       = aws_iam_role.vpc_flow_logs.name
  policy_arn = aws_iam_policy.vpc_flow_logs.arn
}

resource "aws_vpc" "secure_vpc" {
  cidr_block                       = var.vpc_cidr
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = false

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc"
  })
}

resource "aws_subnet" "private_subnet" {
  vpc_id                          = aws_vpc.secure_vpc.id
  cidr_block                      = var.private_subnet_cidr
  availability_zone               = var.private_subnet_az
  map_public_ip_on_launch         = false
  private_dns_hostname_type_on_launch = "ip-name"

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-subnet"
    Tier = "private"
  })
}

resource "aws_network_acl" "private_acl" {
  vpc_id     = aws_vpc.secure_vpc.id
  subnet_ids = [aws_subnet.private_subnet.id]

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-nacl"
  })
}

resource "aws_network_acl_rule" "ingress_https_allow" {
  network_acl_id = aws_network_acl.private_acl.id
  egress         = false
  rule_number    = 100
  protocol       = "6"
  rule_action    = "allow"
  cidr_block     = var.allowed_ingress_cidr
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "ingress_ephemeral_allow" {
  network_acl_id = aws_network_acl.private_acl.id
  egress         = false
  rule_number    = 110
  protocol       = "6"
  rule_action    = "allow"
  cidr_block     = var.allowed_egress_cidr
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "ingress_deny_all" {
  network_acl_id = aws_network_acl.private_acl.id
  egress         = false
  rule_number    = 200
  protocol       = "-1"
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_rule" "egress_https_allow" {
  network_acl_id = aws_network_acl.private_acl.id
  egress         = true
  rule_number    = 100
  protocol       = "6"
  rule_action    = "allow"
  cidr_block     = var.allowed_egress_cidr
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "egress_ephemeral_allow" {
  network_acl_id = aws_network_acl.private_acl.id
  egress         = true
  rule_number    = 110
  protocol       = "6"
  rule_action    = "allow"
  cidr_block     = var.allowed_ingress_cidr
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "egress_deny_all" {
  network_acl_id = aws_network_acl.private_acl.id
  egress         = true
  rule_number    = 200
  protocol       = "-1"
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_flow_log" "vpc" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.secure_vpc.id
  max_aggregation_interval = 60

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-log"
  })
}
