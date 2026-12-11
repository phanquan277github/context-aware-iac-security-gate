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

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
}

variable "environment" {
  description = "Environment name"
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

variable "availability_zone" {
  description = "Availability zone for the subnet"
  type        = string
}

variable "allowed_ingress_cidrs" {
  description = "CIDR blocks allowed to access the subnet over HTTPS"
  type        = list(string)
}

variable "allowed_egress_cidrs" {
  description = "CIDR blocks allowed for outbound HTTPS from the subnet"
  type        = list(string)
}

variable "flow_logs_retention_days" {
  description = "Retention period for VPC Flow Logs"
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
        Sid    = "AllowRootAccountAdministration"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action = [
          "kms:CreateAlias",
          "kms:CreateGrant",
          "kms:CreateKey",
          "kms:Decrypt",
          "kms:DescribeKey",
          "kms:DisableKey",
          "kms:EnableKey",
          "kms:Encrypt",
          "kms:GenerateDataKey",
          "kms:GenerateDataKeyWithoutPlaintext",
          "kms:GetKeyPolicy",
          "kms:GetKeyRotationStatus",
          "kms:ListAliases",
          "kms:ListGrants",
          "kms:ListKeyPolicies",
          "kms:ListResourceTags",
          "kms:PutKeyPolicy",
          "kms:ReEncryptFrom",
          "kms:ReEncryptTo",
          "kms:RetireGrant",
          "kms:RevokeGrant",
          "kms:ScheduleKeyDeletion",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:UpdateAlias",
          "kms:UpdateKeyDescription"
        ]
        Resource = "*"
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
          "kms:GenerateDataKey",
          "kms:GenerateDataKeyWithoutPlaintext",
          "kms:ReEncryptFrom",
          "kms:ReEncryptTo"
        ]
        Resource = "*"
        Condition = {
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:arn" = aws_cloudwatch_log_group.vpc_flow_logs.arn
          }
        }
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

resource "aws_vpc" "secure_vpc" {
  cidr_block                       = var.vpc_cidr
  enable_dns_support               = true
  enable_dns_hostnames             = true
  enable_network_address_usage_metrics = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc"
  })
}

resource "aws_subnet" "private_subnet" {
  vpc_id                          = aws_vpc.secure_vpc.id
  cidr_block                      = var.private_subnet_cidr
  availability_zone               = var.availability_zone
  map_public_ip_on_launch         = false
  private_dns_hostname_type_on_launch = "ip-name"

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-subnet"
    Tier = "private"
  })
}

resource "aws_network_acl" "private_nacl" {
  vpc_id     = aws_vpc.secure_vpc.id
  subnet_ids = [aws_subnet.private_subnet.id]

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-nacl"
  })
}

resource "aws_network_acl_rule" "ingress_https_allow" {
  for_each = {
    for idx, cidr in var.allowed_ingress_cidrs : idx => cidr
  }

  network_acl_id = aws_network_acl.private_nacl.id
  rule_number    = 100 + each.key
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = each.value
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "ingress_ephemeral_allow" {
  for_each = {
    for idx, cidr in var.allowed_ingress_cidrs : idx => cidr
  }

  network_acl_id = aws_network_acl.private_nacl.id
  rule_number    = 200 + each.key
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = each.value
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "egress_https_allow" {
  for_each = {
    for idx, cidr in var.allowed_egress_cidrs : idx => cidr
  }

  network_acl_id = aws_network_acl.private_nacl.id
  rule_number    = 100 + each.key
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = each.value
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "egress_ephemeral_allow" {
  for_each = {
    for idx, cidr in var.allowed_egress_cidrs : idx => cidr
  }

  network_acl_id = aws_network_acl.private_nacl.id
  rule_number    = 200 + each.key
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = each.value
  from_port      = 1024
  to_port        = 65535
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flow-logs/${var.environment}"
  retention_in_days = var.flow_logs_retention_days
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs"
  })
}

resource "aws_iam_role" "flow_logs" {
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

resource "aws_iam_policy" "flow_logs" {
  name        = "${var.environment}-vpc-flow-logs-policy"
  description = "Least-privilege policy for publishing VPC Flow Logs to CloudWatch Logs"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCreateAndWriteFlowLogs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogDelivery",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs-policy"
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs" {
  role       = aws_iam_role.flow_logs.name
  policy_arn = aws_iam_policy.flow_logs.arn
}

resource "aws_flow_log" "vpc" {
  iam_role_arn             = aws_iam_role.flow_logs.arn
  log_destination          = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type     = "cloud-watch-logs"
  traffic_type             = "ALL"
  vpc_id                   = aws_vpc.secure_vpc.id
  max_aggregation_interval = 60

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-log"
  })
}
