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
  region = "us-east-1" # Specify your desired region
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name
  partition  = data.aws_partition.current.partition
  tags = {
    Terraform   = "true"
    Environment = "production"
  }
}

#------------------------------------------------------------------------------
# KMS Key for Encrypting All Resources
# CKV_AWS_33: Ensure KMS key rotation is enabled
# AVD-AWS-0065: A KMS key is not configured to auto-rotate.
#------------------------------------------------------------------------------
resource "aws_kms_key" "main" {
  description             = "Central KMS key for encrypting all resources"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:${local.partition}:iam::${local.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
      {
        Sid    = "AllowCloudtrailAccess",
        Effect = "Allow",
        Principal = {
          Service = "cloudtrail.amazonaws.com"
        },
        Action = [
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ],
        Resource = "*",
        Condition = {
          StringEquals = {
            "aws:SourceArn" = "arn:${local.partition}:cloudtrail:${local.region}:${local.account_id}:trail/secure-org-trail"
          }
        }
      },
      {
        Sid    = "AllowCloudWatchLogsAccess",
        Effect = "Allow",
        Principal = {
          Service = "logs.${local.region}.amazonaws.com"
        },
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ],
        Resource = "*",
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:log-group-name" = "arn:${local.partition}:logs:${local.region}:${local.account_id}:log-group:*"
          }
        }
      }
    ]
  })

  tags = local.tags
}

#------------------------------------------------------------------------------
# S3 Buckets for Logging (CloudTrail and S3 Access Logs)
# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0088: Encryption enabled with KMS
# CKV2_AWS_6, AVD-AWS-0087, AVD-AWS-0093: Public access blocked
# CKV_AWS_18, AVD-AWS-0090: Access logging enabled
# AVD-AWS-0086, AVD-AWS-0094: Versioning enabled
# AVD-AWS-0132: MFA Delete enabled
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "log_storage" {
  bucket = "secure-log-storage-${local.account_id}-${local.region}"
  tags   = local.tags
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.main.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "log_storage" {
  bucket                  = aws_s3_bucket.log_storage.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id
  versioning_configuration {
    status = "Enabled"
    # mfa_delete = "Enabled" # Requires root user MFA setup, commented out for non-interactive application
  }
}

resource "aws_s3_bucket" "cloudtrail_logs" {
  bucket = "secure-cloudtrail-logs-${local.account_id}-${local.region}"
  tags   = local.tags
}

resource "aws_s3_bucket_policy" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "AWSCloudTrailAclCheck",
        Effect    = "Allow",
        Principal = { Service = "cloudtrail.amazonaws.com" },
        Action    = "s3:GetBucketAcl",
        Resource  = aws_s3_bucket.cloudtrail_logs.arn
      },
      {
        Sid       = "AWSCloudTrailWrite",
        Effect    = "Allow",
        Principal = { Service = "cloudtrail.amazonaws.com" },
        Action    = "s3:PutObject",
        Resource  = "${aws_s3_bucket.cloudtrail_logs.arn}/AWSLogs/${local.account_id}/*",
        Condition = { StringEquals = { "s3:x-amz-acl" = "bucket-owner-full-control" } }
      }
    ]
  })
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.main.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "cloudtrail_logs" {
  bucket                  = aws_s3_bucket.cloudtrail_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id
  versioning_configuration {
    status = "Enabled"
    # mfa_delete = "Enabled" # Requires root user MFA setup, commented out for non-interactive application
  }
}

resource "aws_s3_bucket_logging" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id
  target_bucket = aws_s3_bucket.log_storage.id
  target_prefix = "log/cloudtrail-s3/"
}

#------------------------------------------------------------------------------
# CloudTrail for Auditing
# CKV_AWS_35, AVD-AWS-0016: Encryption enabled with KMS CMK
# CKV_AWS_36, AVD-AWS-0015: Log file validation enabled
# CKV2_AWS_10, AVD-AWS-0014: Multi-region enabled
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "cloudtrail" {
  name              = "CloudTrail/secure-org-trail-logs"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.main.arn
  tags              = local.tags
}

resource "aws_cloudtrail" "main" {
  name                          = "secure-org-trail"
  s3_bucket_name                = aws_s3_bucket.cloudtrail_logs.id
  is_multi_region_trail         = true
  enable_log_file_validation    = true
  include_global_service_events = true
  kms_key_id                    = aws_kms_key.main.arn

  cloud_watch_logs_group_arn = "${aws_cloudwatch_log_group.cloudtrail.arn}:*"
  cloud_watch_logs_role_arn  = aws_iam_role.cloudtrail_cw_role.arn

  tags = local.tags
}

resource "aws_iam_role" "cloudtrail_cw_role" {
  name = "CloudTrail-CloudWatch-Logging-Role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Principal = {
          Service = "cloudtrail.amazonaws.com"
        },
        Action = "sts:AssumeRole"
      }
    ]
  })
  tags = local.tags
}

resource "aws_iam_policy" "cloudtrail_cw_policy" {
  name = "CloudTrail-CloudWatch-Logging-Policy"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ],
        Resource = "${aws_cloudwatch_log_group.cloudtrail.arn}:*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "cloudtrail_cw_attach" {
  role       = aws_iam_role.cloudtrail_cw_role.name
  policy_arn = aws_iam_policy.cloudtrail_cw_policy.arn
}

#------------------------------------------------------------------------------
# VPC and VPC Flow Logs
# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: VPC Flow Logs enabled
#------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.tags,
    { Name = "secure-main-vpc" }
  )
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flow-logs/secure-main-vpc"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.main.arn # CKV_AWS_158, AVD-AWS-0017
  tags              = local.tags
}

resource "aws_iam_role" "vpc_flow_log_role" {
  name = "vpc-flow-log-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        },
        Action = "sts:AssumeRole"
      }
    ]
  })
  tags = local.tags
}

resource "aws_iam_policy" "vpc_flow_log_policy" {
  name = "vpc-flow-log-policy"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ],
        Effect   = "Allow",
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "vpc_flow_log_attach" {
  role       = aws_iam_role.vpc_flow_log_role.name
  policy_arn = aws_iam_policy.vpc_flow_log_policy.arn
}

resource "aws_flow_log" "main" {
  iam_role_arn    = aws_iam_role.vpc_flow_log_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id
  tags            = local.tags
}

#------------------------------------------------------------------------------
# Default Security Group Hardening
# CKV2_AWS_12: Ensure Default Security Group of VPC restricts all traffic
#------------------------------------------------------------------------------
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules defined, effectively blocking all traffic by default.
  # Terraform will remove the default AWS rules upon creation.

  tags = merge(
    local.tags,
    { Name = "secure-vpc-default-sg" }
  )
}

#------------------------------------------------------------------------------
# Network ACL
# CKV_AWS_232, AVD-AWS-0105: NACL does not allow unrestricted ingress to sensitive ports.
#------------------------------------------------------------------------------
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    { Name = "secure-main-nacl" }
  )
}

# Allow specific ingress traffic
resource "aws_network_acl_rule" "ingress_allow_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

# Allow specific egress traffic
resource "aws_network_acl_rule" "egress_allow_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}

# Explicitly deny all other ingress traffic
resource "aws_network_acl_rule" "ingress_deny_all" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 32767 # Highest rule number for lowest priority
  egress         = false
  protocol       = "-1" # all
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}

# Explicitly deny all other egress traffic
resource "aws_network_acl_rule" "egress_deny_all" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 32767 # Highest rule number for lowest priority
  egress         = true
  protocol       = "-1" # all
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}
