terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.region
}

#------------------------------------------------------------------------------
# VARIABLES
#------------------------------------------------------------------------------

variable "region" {
  description = "AWS region for the infrastructure."
  type        = string
  default     = "us-east-1"
}

variable "primary_bucket_name" {
  description = "Unique name for the primary S3 bucket."
  type        = string
}

variable "logging_bucket_name" {
  description = "Unique name for the S3 bucket that will store access logs."
  type        = string
}

variable "common_tags" {
  description = "A map of common tags to apply to all resources."
  type        = map(string)
  default     = {
    ManagedBy   = "Terraform"
    Environment = "production"
  }
}

#------------------------------------------------------------------------------
# KMS KEY FOR S3 ENCRYPTION
#------------------------------------------------------------------------------

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = var.common_tags
}

#------------------------------------------------------------------------------
# S3 BUCKET FOR LOGGING (TARGET)
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "logging_bucket" {
  bucket = var.logging_bucket_name

  tags = var.common_tags
}

# Security Control: Block all public access to the logging bucket.
resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption with a customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable versioning to protect against accidental deletion or overwrite.
resource "aws_s3_bucket_versioning" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Apply a least-privilege bucket policy.
# This policy allows the S3 logging service principal to write log objects to this bucket.
resource "aws_s3_bucket_policy" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  policy = data.aws_iam_policy_document.logging_bucket_policy.json
}

data "aws_iam_policy_document" "logging_bucket_policy" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = [
      "s3:PutObject",
    ]
    resources = [
      "${aws_s3_bucket.logging_bucket.arn}/log/*",
    ]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.primary_bucket.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

data "aws_caller_identity" "current" {}

#------------------------------------------------------------------------------
# PRIMARY S3 BUCKET (SOURCE)
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "primary_bucket" {
  bucket = var.primary_bucket_name

  tags = var.common_tags
}

# Security Control: Block all public access to the primary bucket.
resource "aws_s3_bucket_public_access_block" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption with a customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable versioning to protect against accidental deletion or overwrite.
resource "aws_s3_bucket_versioning" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable server access logging for the primary bucket.
# Logs will be delivered to the dedicated logging bucket.
resource "aws_s3_bucket_logging" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/"
}
