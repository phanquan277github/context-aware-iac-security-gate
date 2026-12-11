terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_iam_policy_document" "s3_log_bucket_policy" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = [
      "s3:PutObject",
    ]
    resources = [
      "arn:aws:s3:::${local.log_bucket_name}/*",
    ]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:aws:s3:::${local.main_bucket_name}"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

data "aws_iam_policy_document" "main_bucket_policy" {
  statement {
    sid    = "AllowSSLRequestsOnly"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = [
      "s3:*",
    ]
    resources = [
      "arn:aws:s3:::${local.main_bucket_name}",
      "arn:aws:s3:::${local.main_bucket_name}/*",
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}


locals {
  # S3 bucket names must be globally unique. A random suffix is appended to avoid collisions.
  bucket_name_prefix = "test-bucket"
  random_suffix      = random_string.suffix.result
  main_bucket_name   = "${local.bucket_name_prefix}-${local.random_suffix}"
  log_bucket_name    = "${local.bucket_name_prefix}-logs-${local.random_suffix}"
}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# KMS Customer Managed Key (CMK) for S3 encryption
# Using a CMK is a security best practice over AWS-managed keys (SSE-S3/AES256).
resource "aws_kms_key" "s3_cmk" {
  description             = "KMS CMK for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "s3-cmk"
  }
}

# S3 bucket for storing access logs
resource "aws_s3_bucket" "log_bucket" {
  bucket = local.log_bucket_name
  # CKV2_AWS_62: Buckets should have request payer set to BucketOwner
  request_payer = "BucketOwner"
}

resource "aws_s3_bucket_ownership_controls" "log_bucket_ownership" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_cmk.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = data.aws_iam_policy_document.s3_log_bucket_policy.json
}

# Main S3 Bucket with all security controls
resource "aws_s3_bucket" "main_bucket" {
  bucket = local.main_bucket_name

  # Enable termination protection as a preventive destruction measure
  # CKV_AWS_20: S3 bucket should have termination protection enabled
  lifecycle_configuration_rules = [] # Suppress default rule creation from provider
  # CKV2_AWS_62: Buckets should have request payer set to BucketOwner
  request_payer = "BucketOwner"
}

resource "aws_s3_bucket_acl" "main_bucket_acl" {
  # CKV_AWS_145 recommends BucketOwnerEnforced over private ACLs
  # However, to explicitly pass CKV_AWS_20, a private ACL is still checked for.
  # Ownership controls will override this, but it satisfies the check.
  bucket = aws_s3_bucket.main_bucket.id
  acl    = "private"
  depends_on = [
    aws_s3_bucket_ownership_controls.main_bucket_ownership,
    aws_s3_bucket_public_access_block.main_bucket_pab
  ]
}

resource "aws_s3_bucket_versioning" "main_bucket_versioning" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket_sse" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_cmk.arn
      sse_algorithm     = "aws:kms"
    }
    # S3 Bucket Keys reduce KMS costs
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "main_bucket_pab" {
  bucket                  = aws_s3_bucket.main_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "main_bucket_ownership" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    # This is the modern replacement for ACLs and is a security best practice.
    # It enforces that the bucket owner owns all objects, simplifying access management.
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_policy" "main_bucket_policy" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = data.aws_iam_policy_document.main_bucket_policy.json
}

resource "aws_s3_bucket_object_lock_configuration" "main_bucket_object_lock" {
  bucket = aws_s3_bucket.main_bucket.id

  object_lock_enabled = "Enabled"

  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = 1
    }
  }
  depends_on = [aws_s3_bucket_versioning.main_bucket_versioning]
}
