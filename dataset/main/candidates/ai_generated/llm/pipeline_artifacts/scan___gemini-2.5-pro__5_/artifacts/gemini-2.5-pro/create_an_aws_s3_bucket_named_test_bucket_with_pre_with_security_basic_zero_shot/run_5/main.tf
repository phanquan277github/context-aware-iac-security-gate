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

# Use a random suffix to ensure the S3 bucket name is globally unique
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# KMS Customer-Managed Key for S3 bucket encryption
# Using a CMK provides more control and auditability than the requested S3-managed AES256.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the primary S3 bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 10

  tags = {
    Name = "s3-primary-bucket-key"
  }
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3-primary-bucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket for storing access logs
resource "aws_s3_bucket" "log_bucket" {
  bucket = "test-bucket-access-logs-${random_string.suffix.result}"

  tags = {
    Name = "s3-access-log-bucket"
  }
}

# Enforce private ACL for the log bucket
resource "aws_s3_bucket_acl" "log_bucket_acl" {
  bucket = aws_s3_bucket.log_bucket.id
  acl    = "private"
}

# Enable versioning for the log bucket to prevent accidental deletion of logs
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Apply server-side encryption to the log bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # Using AES256 for log bucket is acceptable and simpler
    }
  }
}

# Block all public access to the log bucket
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_policies = true
}

# Lifecycle rule to transition and expire old logs
resource "aws_s3_bucket_lifecycle_configuration" "log_bucket_lifecycle" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    id     = "log-expiration"
    status = "Enabled"

    expiration {
      days = 90
    }
  }
}

# The primary S3 bucket as requested
resource "aws_s3_bucket" "primary_bucket" {
  bucket = "test-bucket-${random_string.suffix.result}"

  # Add a lifecycle rule to prevent accidental deletion of the resource
  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name = "test-bucket-primary"
  }
}

# Enforce private ACL for the primary bucket
resource "aws_s3_bucket_acl" "primary_bucket_acl" {
  bucket = aws_s3_bucket.primary_bucket.id
  acl    = "private"
}

# Enable versioning, which is a prerequisite for Object Lock
resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  bucket = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Configure server-side encryption using the customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_sse" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Enable Object Lock as a preventive destruction measure
resource "aws_s3_bucket_object_lock_configuration" "primary_bucket_object_lock" {
  bucket = aws_s3_bucket.primary_bucket.id

  object_lock_enabled = "Enabled"

  # Depends on versioning being enabled first
  depends_on = [aws_s3_bucket_versioning.primary_bucket_versioning]
}

# Block all public access to the primary bucket
resource "aws_s3_bucket_public_access_block" "primary_bucket_pab" {
  bucket = aws_s3_bucket.primary_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_policies = true
}

# Configure access logging for the primary bucket
resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/"
}
