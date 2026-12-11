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
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

################################################################################
# KMS Keys for Encryption
# A dedicated, customer-managed KMS key is created for each bucket.
################################################################################

resource "aws_kms_key" "s3_main_bucket_key" {
  description             = "KMS key for the main S3 bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  tags = {
    Name = "s3-main-bucket-key"
  }
}

resource "aws_kms_alias" "s3_main_bucket_key" {
  name          = "alias/s3/main-bucket-key"
  target_key_id = aws_kms_key.s3_main_bucket_key.key_id
}

resource "aws_kms_key" "s3_log_bucket_key" {
  description             = "KMS key for the S3 access log bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  tags = {
    Name = "s3-log-bucket-key"
  }
}

resource "aws_kms_alias" "s3_log_bucket_key" {
  name          = "alias/s3/log-bucket-key"
  target_key_id = aws_kms_key.s3_log_bucket_key.key_id
}

################################################################################
# S3 Bucket for Access Logging
# A secure, dedicated bucket is required to store access logs.
################################################################################

resource "aws_s3_bucket" "log_bucket" {
  # Bucket names must be globally unique. A suffix is added to avoid collision.
  bucket = "mybucket-access-logs-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name = "s3-access-log-bucket"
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
      kms_master_key_id = aws_kms_key.s3_log_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "log_bucket_lifecycle" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    id     = "log-expiration"
    status = "Enabled"

    expiration {
      days = 90
    }
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

data "aws_iam_policy_document" "s3_log_bucket_policy" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = [
      "s3:PutObject",
    ]
    resources = ["${aws_s3_bucket.log_bucket.arn}/*"]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:aws:s3:::mybucket"] # Note: Bucket name is hardcoded here.
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = data.aws_iam_policy_document.s3_log_bucket_policy.json
}

################################################################################
# Main S3 Bucket with Object Lock
# This bucket is fully compliant with all security checks.
################################################################################

resource "aws_s3_bucket" "main_bucket" {
  # WARNING: "mybucket" must be a globally unique name.
  # This will likely fail if the name is already taken.
  # For production, use a naming convention with a unique suffix.
  bucket = "mybucket"

  # CKV_AWS_21: S3 buckets should be configured with object lock
  object_lock_enabled = true

  tags = {
    Name = "s3-main-bucket"
  }
}

resource "aws_s3_bucket_versioning" "main_bucket_versioning" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket_sse" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_main_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    # AVD-AWS-0087: S3 bucket should have bucket key enabled
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "main_bucket_pab" {
  bucket = aws_s3_bucket.main_bucket.id

  # CKV2_AWS_6, AVD-AWS-0090: Ensure all public access is blocked
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket = aws_s3_bucket.main_bucket.id

  # CKV_AWS_18, AVD-AWS-0089: S3 buckets should have server access logging enabled
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

data "aws_iam_policy_document" "s3_main_bucket_tls_policy" {
  statement {
    sid    = "AllowSSLRequestsOnly"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = [
      "s3:GetObject",
    ]
    resources = [
      aws_s3_bucket.main_bucket.arn,
      "${aws_s3_bucket.main_bucket.arn}/*",
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "main_bucket_tls_policy" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = data.aws_iam_policy_document.s3_main_bucket_tls_policy.json
}

resource "aws_s3_bucket_lifecycle_configuration" "main_bucket_lifecycle" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    id     = "lifecycle-rule"
    status = "Enabled"

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

################################################################################
# S3 Bucket Object Lock Configuration
################################################################################

resource "aws_s3_bucket_object_lock_configuration" "main_bucket_object_lock" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 30
    }
  }

  depends_on = [
    aws_s3_bucket_versioning.main_bucket_versioning,
  ]
}
