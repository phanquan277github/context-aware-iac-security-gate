terraform {
  required_version = ">= 1.3.0"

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

locals {
  # Centralized tagging strategy for resource identification and cost allocation
  tags = {
    Terraform   = "true"
    Environment = "secure-example"
    Project     = "vpc-nacl-setup"
  }
}

#------------------------------------------------------------------------------
# KMS Key for Encrypting Logs
#------------------------------------------------------------------------------

resource "aws_kms_key" "logs_key" {
  description             = "KMS key for encrypting CloudTrail and VPC Flow Logs"
  deletion_window_in_days = 7 # Set a minimal but safe deletion window for non-prod
  enable_key_rotation     = true

  # Security Control: Apply least-privilege key policy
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
      # Allow CloudTrail to use the key for encryption
      {
        Sid    = "AllowCloudTrailEncryption"
        Effect = "Allow"
        Principal = {
          Service = "cloudtrail.amazonaws.com"
        }
        Action = [
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:SourceArn" = "arn:aws:cloudtrail:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:trail/management-events-trail"
          }
        }
      }
    ]
  })

  tags = local.tags
}

resource "aws_kms_alias" "logs_key_alias" {
  name          = "alias/logs-encryption-key"
  target_key_id = aws_kms_key.logs_key.id
}

#------------------------------------------------------------------------------
# Foundational Security: S3, CloudTrail, and VPC Flow Logs
#------------------------------------------------------------------------------

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Security Control: S3 bucket for storing access logs from other AWS services
resource "aws_s3_bucket" "access_logs" {
  bucket = "secure-access-logs-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.name}"

  tags = local.tags
}

# Security Control: Enforce secure S3 bucket configuration for access logs
resource "aws_s3_bucket_ownership_controls" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "access_logs" {
  depends_on = [aws_s3_bucket_ownership_controls.access_logs]

  bucket = aws_s3_bucket.access_logs.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_versioning" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  versioning_configuration {
    status = "Enabled" # Security Control: Enable versioning for durability
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  # Security Control: Enable encryption at rest with AWS-managed keys (SSE-S3)
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  # Security Control: Disable all public access
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: S3 bucket for CloudTrail logs
resource "aws_s3_bucket" "cloudtrail_logs" {
  bucket = "secure-cloudtrail-logs-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.name}"

  tags = local.tags
}

resource "aws_s3_bucket_policy" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  # Security Control: Resource-based policy granting CloudTrail write access
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AWSCloudTrailAclCheck"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "s3:GetBucketAcl"
        Resource  = aws_s3_bucket.cloudtrail_logs.arn
      },
      {
        Sid       = "AWSCloudTrailWrite"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.cloudtrail_logs.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*"
        Condition = {
          StringEquals = { "s3:x-amz-acl" = "bucket-owner-full-control" }
        }
      },
    ]
  })
}

resource "aws_s3_bucket_versioning" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  rule {
    apply_server_side_encryption_by_default {
      # Security Control: Encrypt CloudTrail logs with the customer-managed KMS key
      kms_master_key_id = aws_kms_key.logs_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  # Security Control: Enable S3 access logging for the CloudTrail bucket
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "log/cloudtrail/"
}

# Security Control: Enable AWS CloudTrail for API logging and monitoring
resource "aws_cloudtrail" "management_events_trail" {
  name                          = "management-events-trail"
  s3_bucket_name                = aws_s3_bucket.cloudtrail_logs.id
  s3_key_prefix                 = "cloudtrail"
  include_global_service_events = true
  is_multi_region_trail         = true
  enable_logging                = true
  kms_key_id                    = aws_kms_key.logs_key.arn
  # Security Control: Enable log file validation
  enable_log_file_validation = true

  tags = local.tags
}

#------------------------------------------------------------------------------
# VPC and Network ACL
#------------------------------------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.tags, {
    Name = "main-vpc"
  })
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  # Security Note: The default NACL associated with subnets is more permissive.
  # This custom NACL provides fine-grained control. Subnets must be explicitly
  # associated with this NACL to inherit its rules.

  tags = merge(local.tags, {
    Name = "main-nacl"
  })
}

# Security Control: Specific ingress rule as requested.
resource "aws_network_acl_rule" "allow_http_ingress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # 6 for TCP
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

# Security Control: Specific egress rule as requested.
resource "aws_network_acl_rule" "allow_https_egress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}

# Security Note: NACLs are stateless. Return traffic must be explicitly allowed.
# This rule allows return traffic for the HTTPS egress request. Ephemeral ports
# are typically in the range 1024-65535.
resource "aws_network_acl_rule" "allow_ephemeral_ingress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 1024
  to_port        = 65535
}

# Security Note: NACLs are stateless. This rule allows return traffic for the
# HTTP ingress request on ephemeral ports.
resource "aws_network_acl_rule" "allow_ephemeral_egress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 1024
  to_port        = 65535
}

#------------------------------------------------------------------------------
# VPC Flow Logging (Mandatory Security Control)
#------------------------------------------------------------------------------

# Security Control: CloudWatch Log Group to store VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/main-vpc"
  retention_in_days = 90 # Configure log retention period as per compliance needs
  kms_key_id        = aws_kms_key.logs_key.arn

  tags = local.tags
}

# Security Control: IAM Role for VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "vpc-flow-logs-role"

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

  tags = local.tags
}

# Security Control: Least-privilege IAM policy for the Flow Logs role
resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs_role.id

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

# Security Control: Enable VPC Flow Logs for the VPC
resource "aws_flow_log" "main_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  # Use a custom format for more detailed logging
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  tags = local.tags
}
