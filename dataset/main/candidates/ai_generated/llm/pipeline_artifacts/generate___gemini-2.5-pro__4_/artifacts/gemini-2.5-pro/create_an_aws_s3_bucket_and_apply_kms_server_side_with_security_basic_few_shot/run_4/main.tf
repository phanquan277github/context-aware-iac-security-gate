terraform {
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

variable "primary_bucket_name" {
  description = "The name for the primary S3 bucket. Must be globally unique."
  type        = string
}

variable "logging_bucket_name" {
  description = "The name for the S3 bucket to store access logs. Must be globally unique."
  type        = string
}

variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "A map of common tags to apply to all resources."
  type        = map(string)
  default     = {}
}

data "aws_caller_identity" "current" {}

#------------------------------------------------------------------------------
# KMS Key for S3 Encryption
#------------------------------------------------------------------------------

resource "aws_kms_key" "s3_kms_key" {
  # Security Control: Define a customer-managed KMS key for granular control over data encryption.
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Control: Enable automatic key rotation.

  tags = var.common_tags
}

resource "aws_kms_alias" "s3_kms_key_alias" {
  name          = "alias/${var.primary_bucket_name}-s3-key"
  target_key_id = aws_kms_key.s3_kms_key.key_id
}

#------------------------------------------------------------------------------
# S3 Bucket for Access Logs
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "log_bucket" {
  # This bucket is used exclusively for storing access logs from other AWS services.
  bucket = var.logging_bucket_name

  tags = var.common_tags
}

resource "aws_s3_bucket_public_access_block" "log_bucket" {
  # Security Control: Block all public access to the logging bucket.
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  # Security Control: Enforce server-side encryption (SSE-S3) for all objects in the logging bucket.
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "log_bucket" {
  # Security Control: Enable versioning to protect against accidental deletion or overwrite of logs.
  bucket = aws_s3_bucket.log_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

#------------------------------------------------------------------------------
# Primary S3 Bucket with Security Controls
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.primary_bucket_name

  tags = var.common_tags
}

resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  # Security Control: Block all public access to the primary bucket.
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  # Security Control: Enable server-side encryption at rest using the dedicated KMS key.
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
    }
    # Security Control: Use a bucket-level key to reduce requests to KMS and lower costs.
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "secure_bucket" {
  # Security Control: Enable detailed server access logging.
  bucket        = aws_s3_bucket.secure_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "s3-access-logs/${var.primary_bucket_name}/"
}

resource "aws_s3_bucket_versioning" "secure_bucket" {
  # Security Control: Enable versioning to preserve, retrieve, and restore every version of every object.
  bucket = aws_s3_bucket.secure_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_policy" "secure_bucket" {
  # Security Control: Enforce encryption in transit by denying any request that does not use TLS.
  bucket = aws_s3_bucket.secure_bucket.id
  policy = data.aws_iam_policy_document.require_tls.json
}

data "aws_iam_policy_document" "require_tls" {
  statement {
    sid    = "AllowSSLRequestsOnly"
    effect = "Deny"
    principals {
      type        = "AWS"
      identifiers = ["*"]
    }
    actions = [
      "s3:*"
    ]
    resources = [
      aws_s3_bucket.secure_bucket.arn,
      "${aws_s3_bucket.secure_bucket.arn}/*",
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}
