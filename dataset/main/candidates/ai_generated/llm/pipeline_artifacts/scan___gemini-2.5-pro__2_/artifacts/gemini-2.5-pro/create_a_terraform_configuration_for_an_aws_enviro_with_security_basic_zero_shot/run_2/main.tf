terraform {
  required_version = ">= 1.2"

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

# --- KMS Customer-Managed Key (CMK) ---
# A customer-managed KMS key for encrypting S3 bucket objects.
# Enables key rotation for enhanced security, a crucial best practice.
resource "aws_kms_key" "s3_cmk" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Control: Enable automatic key rotation.

  tags = {
    Name        = "s3-encryption-key"
    Environment = "production"
  }
}

# --- S3 Bucket for Access Logs ---
# A separate, secure bucket to store access logs from the main S3 bucket.
# This follows the logging and monitoring security principle.
resource "aws_s3_bucket" "log_bucket" {
  # NOTE: S3 bucket names must be globally unique.
  # Update this to a unique name for your environment.
  bucket = "my-secure-app-access-logs-unique-name-12345"

  tags = {
    Name        = "s3-access-log-bucket"
    Environment = "production"
  }
}

# Security Control: Block all public access for the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce versioning on the log bucket to prevent tampering.
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# --- Main S3 Bucket ---
# The primary S3 bucket for application data.
resource "aws_s3_bucket" "main_bucket" {
  # NOTE: S3 bucket names must be globally unique.
  # Update this to a unique name for your environment.
  bucket = "my-secure-application-bucket-unique-name-12345"

  tags = {
    Name        = "main-application-bucket"
    Environment = "production"
  }
}

# Security Control: Block all public access for the main S3 bucket.
# This is a critical security measure to prevent data exposure.
resource "aws_s3_bucket_public_access_block" "main_bucket_pab" {
  bucket = aws_s3_bucket.main_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning to protect against accidental deletion/overwrite.
resource "aws_s3_bucket_versioning" "main_bucket_versioning" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce server-side encryption (at rest) using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket_sse" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_cmk.arn
      sse_algorithm     = "aws:kms"
    }
    # S3 Bucket Key reduces KMS requests cost and improves performance.
    bucket_key_enabled = true
  }
}

# Security Control: Configure server access logging for the main bucket.
resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/"
}

# Security Control: Enforce encryption in transit by denying insecure (non-HTTPS) requests.
resource "aws_s3_bucket_policy" "main_bucket_deny_insecure_transport" {
  bucket = aws_s3_bucket.main_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyInsecureTransport"
        Action    = "s3:*"
        Effect    = "Deny"
        Resource = [
          aws_s3_bucket.main_bucket.arn,
          "${aws_s3_bucket.main_bucket.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
        Principal = "*"
      },
    ]
  })
}
