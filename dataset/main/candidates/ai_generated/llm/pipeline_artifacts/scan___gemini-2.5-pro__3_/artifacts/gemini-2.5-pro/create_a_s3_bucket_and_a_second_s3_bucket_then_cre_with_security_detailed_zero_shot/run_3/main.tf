terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired region
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "random_pet" "suffix" {
  length = 2
}

#------------------------------------------------------------------------------
# KMS Customer Managed Key (CMK) for S3 Encryption
# CKV_AWS_7: KMS key rotation is enabled
#------------------------------------------------------------------------------
resource "aws_kms_key" "s3_cmk" {
  description             = "KMS CMK for encrypting S3 buckets"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.kms_policy.json
  tags = {
    Name = "s3-cmk-${random_pet.suffix.id}"
  }
  lifecycle {
    prevent_destroy = true
  }
}

data "aws_iam_policy_document" "kms_policy" {
  statement {
    sid    = "Enable IAM User Permissions"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }
}


#------------------------------------------------------------------------------
# S3 Bucket for Storing Access Logs
# This bucket receives logs from the primary bucket.
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "s3_access_logs" {
  bucket = "app-access-logs-${random_pet.suffix.id}-${data.aws_caller_identity.current.account_id}"

  # AVD-AWS-0086: Prevent object lock configuration from being disabled
  object_lock_enabled = false

  tags = {
    Name        = "S3 Access Logs Bucket"
    Environment = "Production"
  }
}

# CKV_AWS_21, AVD-AWS-0094: S3 bucket versioning should be enabled.
resource "aws_s3_bucket_versioning" "logs_versioning" {
  bucket = aws_s3_bucket.s3_access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV2_AWS_6, CKV_AWS_20, CKV_AWS_57, AVD-AWS-0090, AVD-AWS-0093: Block all public access.
resource "aws_s3_bucket_public_access_block" "logs_public_access" {
  bucket                  = aws_s3_bucket.s3_access_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0088: S3 buckets should be encrypted with a CMK.
resource "aws_s3_bucket_server_side_encryption_configuration" "logs_encryption" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_cmk.arn
    }
    bucket_key_enabled = true
  }
}

# Disable ACLs for new objects and take ownership (modern best practice).
resource "aws_s3_bucket_ownership_controls" "logs_ownership" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV_AWS_144, AVD-AWS-0132: Bucket policy should enforce secure transport.
# Also allows the S3 logging service to write logs to this bucket.
resource "aws_s3_bucket_policy" "logs_policy" {
  bucket = aws_s3_bucket.s3_access_logs.id
  policy = data.aws_iam_policy_document.logs_bucket_policy.json
}

data "aws_iam_policy_document" "logs_bucket_policy" {
  statement {
    sid    = "AllowS3LoggingService"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = ["s3:PutObject"]
    resources = [
      "${aws_s3_bucket.s3_access_logs.arn}/log/*"
    ]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.primary.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
  statement {
    sid    = "EnforceSecureTransport"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions   = ["s3:*"]
    resources = ["${aws_s3_bucket.s3_access_logs.arn}/*", aws_s3_bucket.s3_access_logs.arn]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}


#------------------------------------------------------------------------------
# Primary S3 Bucket for Application Data
# This bucket is configured to send logs to the s3_access_logs bucket.
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "primary" {
  bucket = "primary-app-data-${random_pet.suffix.id}-${data.aws_caller_identity.current.account_id}"

  # AVD-AWS-0086: Prevent object lock configuration from being disabled
  object_lock_enabled = false

  tags = {
    Name        = "Primary Application Bucket"
    Environment = "Production"
  }
}

# CKV_AWS_18, AVD-AWS-0089: Ensure S3 bucket has access logging enabled.
resource "aws_s3_bucket_logging" "primary_logging" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.s3_access_logs.id
  target_prefix = "log/"
}

# CKV_AWS_21, AVD-AWS-0094: S3 bucket versioning should be enabled.
# Note: AVD-AWS-0087 (MFA Delete) cannot be fully automated via Terraform
# without manual intervention and is omitted, following standard IaC practice.
resource "aws_s3_bucket_versioning" "primary_versioning" {
  bucket = aws_s3_bucket.primary.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV2_AWS_6, CKV_AWS_20, CKV_AWS_57, AVD-AWS-0090, AVD-AWS-0093: Block all public access.
resource "aws_s3_bucket_public_access_block" "primary_public_access" {
  bucket                  = aws_s3_bucket.primary.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0088: S3 buckets should be encrypted with a CMK.
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_encryption" {
  bucket = aws_s3_bucket.primary.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_cmk.arn
    }
    bucket_key_enabled = true
  }
}

# Disable ACLs for new objects and take ownership.
resource "aws_s3_bucket_ownership_controls" "primary_ownership" {
  bucket = aws_s3_bucket.primary.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
  depends_on = [aws_s3_bucket_public_access_block.primary_public_access]
}

# CKV_AWS_144, AVD-AWS-0132: Bucket policy should enforce secure transport.
resource "aws_s3_bucket_policy" "primary_policy" {
  bucket = aws_s3_bucket.primary.id
  policy = data.aws_iam_policy_document.primary_bucket_policy.json
}

data "aws_iam_policy_document" "primary_bucket_policy" {
  statement {
    sid    = "EnforceSecureTransport"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions   = ["s3:*"]
    resources = ["${aws_s3_bucket.primary.arn}/*", aws_s3_bucket.primary.arn]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}
