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

variable "log_bucket_name" {
  description = "A unique name for the S3 bucket that will store access logs."
  type        = string
}

# --- KMS Key for S3 Encryption ---

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

# --- S3 Bucket for Access Logging ---

resource "aws_s3_bucket" "log_bucket" {
  bucket = var.log_bucket_name
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  # Security: Enforce server-side encryption at rest using AWS KMS
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  # Security: Block all public access to the logging bucket
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  # Security: Enable versioning for data protection and recovery
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_ownership_controls" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  # Security: Set object ownership to BucketOwnerEnforced to disable ACLs for the logging bucket
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# --- Main Application S3 Bucket ---

resource "aws_s3_bucket" "main_bucket" {
  # Note: Bucket name is globally unique
  bucket = "mybucket"
}

resource "aws_s3_bucket_ownership_controls" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  # Control: Set object ownership to allow ACLs as requested
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "main_bucket" {
  # Use bucket reference, not name
  bucket = aws_s3_bucket.main_bucket.id

  # Control: Set a private ACL for the bucket
  acl = "private"

  # Control: Ensure ownership controls are applied before the ACL
  depends_on = [
    aws_s3_bucket_ownership_controls.main_bucket
  ]
}

resource "aws_s3_bucket_public_access_block" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  # Security: Block all public access as a primary security measure
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  # Security: Enforce server-side encryption at rest using a customer-managed KMS key
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    # Security: Use a bucket-level key to reduce KMS costs and API calls
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  # Security: Enable server access logging for audit and security analysis
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "s3-access-logs/${aws_s3_bucket.main_bucket.id}/"
}

resource "aws_s3_bucket_versioning" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  # Security: Enable versioning for data protection, recovery, and to prevent accidental deletion
  versioning_configuration {
    status = "Enabled"
  }
}
