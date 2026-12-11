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

# Use locals for consistent naming and tagging
locals {
  project_name = "secure-s3-kms-app"
  common_tags = {
    Project   = local.project_name
    ManagedBy = "Terraform"
  }
}

# --- KMS Customer-Managed Key (CMK) ---
# This key will be used for S3 server-side encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the primary S3 bucket"
  deletion_window_in_days = 10 # A safe deletion window to prevent accidental key loss.

  # Security Control: Enable automatic key rotation for the CMK.
  enable_key_rotation = true

  tags = local.common_tags
}

# --- S3 Bucket for Access Logs ---
# A separate bucket to store access logs, following AWS best practices.
resource "aws_s3_bucket" "log_bucket" {
  # Bucket names must be globally unique.
  bucket = "${local.project_name}-access-logs-${data.aws_caller_identity.current.account_id}"

  tags = local.common_tags
}

# Security Control: Enforce Block Public Access settings on the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable server-side encryption for the log bucket itself.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# --- Primary S3 Bucket ---
# This is the main data storage bucket.
resource "aws_s3_bucket" "primary_bucket" {
  # Bucket names must be globally unique.
  bucket = "${local.project_name}-primary-data-${data.aws_caller_identity.current.account_id}"

  tags = local.common_tags
}

# Security Control: Enforce server-side encryption using the previously defined KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_sse" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms" # Use KMS for server-side encryption.
    }
    bucket_key_enabled = true # Reduces calls to KMS, lowering costs.
  }
}

# Security Control: Block all public access to the primary bucket.
resource "aws_s3_bucket_public_access_block" "primary_bucket_pab" {
  bucket = aws_s3_bucket.primary_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning to protect against accidental deletion or overwrites.
resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  bucket = aws_s3_bucket.primary_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable detailed access logging for all requests made to the bucket.
resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/"
}

# Security Control: Enforce encryption in transit by denying any requests not using TLS/HTTPS.
resource "aws_s3_bucket_policy" "enforce_tls" {
  bucket = aws_s3_bucket.primary_bucket.id
  policy = data.aws_iam_policy_document.enforce_tls.json
}

data "aws_iam_policy_document" "enforce_tls" {
  statement {
    sid    = "EnforceTLS"
    effect = "Deny"
    principals {
      type        = "AWS"
      identifiers = ["*"]
    }
    actions = [
      "s3:*",
    ]
    resources = [
      aws_s3_bucket.primary_bucket.arn,
      "${aws_s3_bucket.primary_bucket.arn}/*",
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

# Data source to get the current account ID for unique bucket naming.
data "aws_caller_identity" "current" {}
