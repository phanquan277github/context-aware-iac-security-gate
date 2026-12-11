terraform {
  required_version = ">= 1.3"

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

# Security Control: Create a customer-managed KMS key for S3 encryption.
resource "aws_kms_key" "s3_kms_key" {
  description             = "KMS key for the primary S3 bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Enables automatic annual rotation of the key material

  tags = {
    Name = "s3-primary-bucket-key"
  }
}

# Security Control: Create a dedicated, secure bucket for storing access logs.
resource "aws_s3_bucket" "logging_bucket" {
  # Bucket names must be globally unique. Replace with a unique name for your account.
  bucket = "your-unique-secure-s3-access-logs"
}

# Security Control: Block all public access for the logging bucket.
resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce encryption at rest for the logging bucket.
# SSE-S3 (AES256) is sufficient and recommended for log buckets.
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# The primary S3 bucket with security best practices applied.
resource "aws_s3_bucket" "example_bucket" {
  # Bucket names must be globally unique. Replace with a unique name for your account.
  bucket = "your-unique-secure-application-bucket"

  tags = {
    Name        = "example-app-storage"
    Environment = "production"
  }
}

# Security Control: Block all public access as requested.
# This is a critical security measure to prevent accidental data exposure.
resource "aws_s3_bucket_public_access_block" "example_bucket" {
  bucket = aws_s3_bucket.example_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption at rest using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "example_bucket" {
  bucket = aws_s3_bucket.example_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
    # Using a bucket key reduces requests to KMS, lowering costs.
    bucket_key_enabled = true
  }
}

# Security Control: Enable versioning to protect objects from accidental deletion or overwrites.
resource "aws_s3_bucket_versioning" "example_bucket" {
  bucket = aws_s3_bucket.example_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable server access logging for auditing purposes.
resource "aws_s3_bucket_logging" "example_bucket" {
  bucket = aws_s3_bucket.example_bucket.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "access-logs/"
}

# Security Control: Enforce encryption in transit by denying any requests that do not use TLS.
resource "aws_s3_bucket_policy" "example_bucket_tls_only" {
  bucket = aws_s3_bucket.example_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.example_bucket.arn,
          "${aws_s3_bucket.example_bucket.arn}/*",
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
