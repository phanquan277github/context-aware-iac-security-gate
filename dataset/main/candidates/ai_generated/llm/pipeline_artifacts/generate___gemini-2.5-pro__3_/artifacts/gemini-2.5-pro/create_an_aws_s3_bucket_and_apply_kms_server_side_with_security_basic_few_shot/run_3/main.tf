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

variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the primary S3 bucket."
  type        = string
}

variable "logging_bucket_name" {
  description = "The name of the S3 bucket to store access logs."
  type        = string
}

variable "kms_key_alias_name" {
  description = "The alias name for the KMS key."
  type        = string
  default     = "alias/s3-secure-bucket-key"
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

# A dedicated S3 bucket for storing access logs from other AWS services.
resource "aws_s3_bucket" "log_storage" {
  bucket = var.logging_bucket_name
}

# Block all public access for the logging bucket.
resource "aws_s3_bucket_public_access_block" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce server-side encryption (SSE-S3) for the logging bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Bucket policy to allow the S3 logging service principal to write logs.
data "aws_iam_policy_document" "s3_logging_policy" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = [
      "s3:PutObject",
    ]
    resources = [
      "${aws_s3_bucket.log_storage.arn}/*",
    ]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.secure_bucket.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "log_storage" {
  bucket = aws_s3_bucket.log_storage.id
  policy = data.aws_iam_policy_document.s3_logging_policy.json
}

# KMS key for encrypting the primary S3 bucket.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Control: Enable automatic key rotation.
}

# Least-privilege key policy allowing account root to manage and IAM to delegate usage.
data "aws_iam_policy_document" "kms_key_policy" {
  statement {
    sid    = "Enable IAM User Permissions"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }
}

resource "aws_kms_key_policy" "s3_key" {
  key_id = aws_kms_key.s3_key.id
  policy = data.aws_iam_policy_document.kms_key_policy.json
}

# Alias for easier management and reference of the KMS key.
resource "aws_kms_alias" "s3_key" {
  name          = var.kms_key_alias_name
  target_key_id = aws_kms_key.s3_key.id
}

# The primary S3 bucket resource.
resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name
}

# Security Control: Block all public access configurations for the bucket.
resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce encryption at rest using a customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true # Reduces KMS API calls and cost.
  }
}

# Security Control: Enable access logging to the dedicated logging bucket.
resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket        = aws_s3_bucket.secure_bucket.id
  target_bucket = aws_s3_bucket.log_storage.id
  target_prefix = "s3-access-logs/${var.bucket_name}/"

  depends_on = [aws_s3_bucket_policy.log_storage]
}

# Data Resilience: Enable versioning to protect against accidental deletion or modification.
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce encryption in transit by denying requests not using HTTPS.
resource "aws_s3_bucket_policy" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.secure_bucket.arn,
          "${aws_s3_bucket.secure_bucket.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
    ]
  })
}
