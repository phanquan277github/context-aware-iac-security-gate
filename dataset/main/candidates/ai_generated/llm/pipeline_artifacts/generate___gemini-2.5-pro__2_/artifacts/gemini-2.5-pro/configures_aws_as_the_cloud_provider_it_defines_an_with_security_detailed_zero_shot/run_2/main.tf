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

locals {
  prefix      = "secure-example"
  common_tags = {
    Terraform   = "true"
    Environment = "production"
    Project     = "SecureFoundation"
  }
}

#------------------------------------------------------------------------------
# Foundational Security: KMS Customer Managed Key (CMK)
# All resources supporting encryption will use this key.
#------------------------------------------------------------------------------
resource "aws_kms_key" "this" {
  description             = "CMK for encryption of all supported resources"
  deletion_window_in_days = 7
  enable_key_rotation     = true # CKV_AWS_33, AVD-AWS-0065
  tags                    = local.common_tags
}

resource "aws_kms_alias" "this" {
  name          = "alias/${local.prefix}-cmk"
  target_key_id = aws_kms_key.this.key_id
}

#------------------------------------------------------------------------------
# Foundational Security: Central Logging S3 Buckets
# Hardened S3 buckets for storing various logs (S3 Access, CloudTrail, VPC Flow Logs, etc.).
#------------------------------------------------------------------------------

# Bucket to store access logs for the main logging bucket
resource "aws_s3_bucket" "log_storage_meta" {
  bucket = "${local.prefix}-log-storage-meta-${data.aws_caller_identity.current.account_id}"
  tags   = local.common_tags
}

resource "aws_s3_bucket_acl" "log_storage_meta" {
  bucket = aws_s3_bucket.log_storage_meta.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_storage_meta" {
  bucket = aws_s3_bucket.log_storage_meta.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # S3 access logs can only be delivered with AES256
    }
    bucket_key_enabled = false
  }
}

resource "aws_s3_bucket_versioning" "log_storage_meta" {
  bucket = aws_s3_bucket.log_storage_meta.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "log_storage_meta" {
  bucket                  = aws_s3_bucket.log_storage_meta.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Main logging bucket for CloudTrail, VPC Flow Logs, etc.
resource "aws_s3_bucket" "log_storage" {
  bucket = "${local.prefix}-log-storage-${data.aws_caller_identity.current.account_id}"
  tags   = local.common_tags
}

resource "aws_s3_bucket_logging" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id
  # CKV_AWS_18, AVD-AWS-0089: S3 access logging is enabled.
  target_bucket = aws_s3_bucket.log_storage_meta.id
  target_prefix = "s3-access-logs/"
}

resource "aws_s3_bucket_versioning" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id
  # CKV_AWS_21, AVD-AWS-0094: S3 bucket versioning is enabled.
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id
  # CKV2_AWS_6, AVD-AWS-0090: S3 Public Access Block is enabled.
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id
  # CKV_AWS_19, CKV_AWS_145, AVD-AWS-0088: S3 bucket is encrypted with a KMS CMK.
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.this.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

data "aws_iam_policy_document" "log_storage_policy" {
  statement {
    sid       = "Require-TLS"
    effect    = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions   = ["s3:*"]
    resources = [
      aws_s3_bucket.log_storage.arn,
      "${aws_s3_bucket.log_storage.arn}/*",
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id
  # CKV_AWS_144, AVD-AWS-0093: S3 bucket policy requires TLS.
  policy = data.aws_iam_policy_document.log_storage_policy.json
}

#------------------------------------------------------------------------------
# Foundational Security: CloudTrail
# Multi-region, encrypted, and validated CloudTrail for auditability.
#------------------------------------------------------------------------------

data "aws_caller_identity" "current" {}

resource "aws_cloudwatch_log_group" "cloudtrail" {
  name              = "${local.prefix}-cloudtrail-logs"
  retention_in_days = 365
  # CKV_AWS_158, AVD-AWS-0017: CloudWatch Log Group is encrypted with a KMS CMK.
  kms_key_id        = aws_kms_key.this.arn
  tags              = local.common_tags
}

resource "aws_cloudtrail" "this" {
  name                          = "${local.prefix}-trail"
  s3_bucket_name                = aws_s3_bucket.log_storage.id
  s3_key_prefix                 = "cloudtrail"
  is_multi_region_trail         = true # CKV2_AWS_10, AVD-AWS-0162
  enable_logging                = true
  enable_log_file_validation    = true # CKV_AWS_36, AVD-AWS-0015
  include_global_service_events = true
  # CKV_AWS_35, AVD-AWS-0014: CloudTrail logs are encrypted with a KMS CMK.
  kms_key_id = aws_kms_key.this.arn

  # CKV_AWS_65: CloudTrail logs are sent to CloudWatch Logs.
  cloud_watch_logs_group_arn = "${aws_cloudwatch_log_group.cloudtrail.arn}:*"
  cloud_watch_logs_role_arn  = aws_iam_role.cloudtrail_to_cloudwatch.arn

  tags = local.common_tags
}

resource "aws_iam_role" "cloudtrail_to_cloudwatch" {
  name               = "${local.prefix}-cloudtrail-to-cloudwatch-role"
  assume_role_policy = data.aws_iam_policy_document.cloudtrail_assume_role.json
  tags               = local.common_tags
}

data "aws_iam_policy_document" "cloudtrail_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "cloudtrail_to_cloudwatch" {
  name   = "${local.prefix}-cloudtrail-to-cloudwatch-policy"
  role   = aws_iam_role.cloudtrail_to_cloudwatch.id
  policy = data.aws_iam_policy_document.cloudtrail_to_cloudwatch_policy.json
}

data "aws_iam_policy_document" "cloudtrail_to_cloudwatch_policy" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["${aws_cloudwatch_log_group.cloudtrail.arn}:*"]
  }
}

#------------------------------------------------------------------------------
# User Request: VPC and Network ACL
#------------------------------------------------------------------------------

resource "aws_vpc" "this" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = merge(local.common_tags, {
    Name = "${local.prefix}-vpc"
  })
}

# CKV2_AWS_11, AVD-AWS-0102: VPC Flow Logs must be enabled.
resource "aws_flow_log" "this" {
  log_destination_type = "s3"
  log_destination      = aws_s3_bucket.log_storage.arn
  log_format           = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.this.id
  tags                 = local.common_tags

  destination_options {
    file_format                = "parquet"
    per_hour_partition         = true
    append_to_existing_file_path = false
  }
}

# CKV2_AWS_12: Default security group should restrict all traffic.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  # No ingress rules - deny all by default
  # No egress rules - deny all by default

  tags = merge(local.common_tags, {
    Name = "${local.prefix}-default-sg"
  })
}

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.this.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a" # Change as needed
  tags = merge(local.common_tags, {
    Name = "${local.prefix}-private-subnet"
  })
}

resource "aws_network_acl" "this" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = [aws_subnet.private.id]
  tags = merge(local.common_tags, {
    Name = "${local.prefix}-nacl"
  })

  # CKV_AWS_232, AVD-AWS-0105: NACL does not allow unrestricted traffic.
  # User requested ingress rule
  ingress {
    protocol   = "tcp" # 6
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 80
    to_port    = 80
  }

  # User requested egress rule
  egress {
    protocol   = "tcp" # 6
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 443
    to_port    = 443
  }

  # Allow ephemeral port responses for egress
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 1024
    to_port    = 65535
  }

  # Allow ephemeral port responses for ingress
  egress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 1024
    to_port    = 65535
  }
}
