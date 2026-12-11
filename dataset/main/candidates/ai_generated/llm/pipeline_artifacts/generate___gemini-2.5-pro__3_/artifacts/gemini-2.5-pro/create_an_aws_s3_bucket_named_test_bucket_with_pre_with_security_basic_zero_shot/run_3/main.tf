terraform {
  required_version = ">= 1.3.0"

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
  region = "us-east-1"
}

# Use a random suffix to ensure the S3 bucket names are globally unique.
resource "random_id" "suffix" {
  byte_length = 8
}

# Standard tags to apply to all resources.
locals {
  tags = {
    ManagedBy   = "Terraform"
    Environment = "Test"
  }
}

# KMS Customer Managed Key (CMK) for S3 bucket encryption.
# Using a CMK provides more granular control and auditability over encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS CMK for test-bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation.

  tags = local.tags
}

# Alias for the KMS key for easier identification.
resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3/test-bucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket for storing access logs.
# This bucket must also be secure and is a prerequisite for enabling logging on the main bucket.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "test-bucket-logs-${random_id.suffix.hex}"

  # Security Control: Prevent accidental deletion of the log bucket.
  lifecycle {
    prevent_destroy = true
  }

  tags = local.tags
}

# Security Control: Apply private ACL to the log bucket.
resource "aws_s3_bucket_acl" "log_bucket_acl" {
  bucket = aws_s3_bucket.log_bucket.id
  acl    = "private"
}

# Security Control: Enable versioning on the log bucket to preserve log history.
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce encryption at rest for the log bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security Control: Block all public access to the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Main S3 bucket as requested.
resource "aws_s3_bucket" "main" {
  # Note: S3 bucket names must be globally unique. Appending a random suffix.
  bucket = "test-bucket-${random_id.suffix.hex}"

  tags = local.tags
}

# Security Control: Apply private ACL to the main bucket.
resource "aws_s3_bucket_acl" "main_acl" {
  bucket = aws_s3_bucket.main.id
  acl    = "private"
}

# Security Control: Block all public access to the bucket.
# This is a critical security measure to prevent data leaks.
resource "aws_s3_bucket_public_access_block" "main_pab" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control (Preventive Destruction): Enable versioning to protect against
# accidental deletion or overwrites.
resource "aws_s3_bucket_versioning" "main_versioning" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control (Encryption): Enforce server-side encryption at rest
# using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "main_sse" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS costs by using a bucket-level key.
  }
}

# Security Control (Logging): Enable S3 server access logging for audit and security analysis.
resource "aws_s3_bucket_logging" "main_logging" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Security Control (Preventive Destruction): Enable Object Lock.
# This requires versioning and prevents objects from being deleted or overwritten for a fixed amount of time.
resource "aws_s3_bucket_object_lock_configuration" "main_object_lock" {
  bucket = aws_s3_bucket.main.id

  object_lock_enabled = "Enabled"

  # Note: Once enabled, Object Lock cannot be disabled.
  # This configuration is a preventive measure against data destruction.
  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 30
    }
  }

  depends_on = [aws_s3_bucket_versioning.main_versioning]
}
