terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.1"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

# Generate a random suffix to ensure S3 bucket names are globally unique
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# KMS Key for S3 bucket encryption, following the security principle of using customer-managed keys
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the primary S3 bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-primary-bucket-key"
    Environment = "test"
  }
}

# Alias for the KMS key for easier identification and management
resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3-primary-bucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket for storing access logs, a security best practice
resource "aws_s3_bucket" "log_bucket" {
  bucket = "test-bucket-logs-${random_string.suffix.result}"

  tags = {
    Name        = "test-bucket-logs"
    Environment = "test"
  }
}

# Enforce BucketOwnerEnforced for log bucket to disable ACLs
resource "aws_s3_bucket_ownership_controls" "log_bucket_ownership" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Block all public access for the log bucket
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Encrypt the log bucket using AWS-managed keys (SSE-S3)
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Prevent accidental deletion of the log bucket
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Expire old logs to manage costs
resource "aws_s3_bucket_lifecycle_configuration" "log_bucket_lifecycle" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    id     = "expire-logs"
    status = "Enabled"

    expiration {
      days = 90
    }
  }
}

# The primary S3 bucket
resource "aws_s3_bucket" "primary_bucket" {
  # Bucket names must be globally unique. A random suffix is appended.
  bucket = "test-bucket-${random_string.suffix.result}"

  tags = {
    Name        = "test-bucket"
    Environment = "test"
  }
}

# Enforce BucketOwnerEnforced which disables ACLs (including 'private') for simplified, secure access control.
resource "aws_s3_bucket_ownership_controls" "primary_bucket_ownership" {
  bucket = aws_s3_bucket.primary_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Block all public access to the bucket as a critical security control
resource "aws_s3_bucket_public_access_block" "primary_bucket_pab" {
  bucket = aws_s3_bucket.primary_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning to prevent accidental data deletion or overwrites
resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  bucket = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
    # MFA Delete requires configuration on the AWS root account, which cannot be done via Terraform.
    # Set to "Disabled" here but can be enabled manually for enhanced protection.
    mfa_delete = "Disabled"
  }
}

# Configure server-side encryption using a customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_sse" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      # Per security requirements, using a customer-managed KMS key (SSE-KMS) instead of AES256.
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Enable server access logging for audit and security monitoring
resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}
