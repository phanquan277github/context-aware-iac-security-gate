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
  region = "us-east-1"
}

# KMS Customer-Managed Key for S3 bucket encryption
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for secure S3 bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-secure-bucket-key"
    Environment = "production"
  }
}

# S3 bucket to store access logs for the primary bucket
resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-secure-s3-access-logs-bucket-example"

  tags = {
    Name        = "s3-log-bucket"
    Environment = "production"
  }
}

# Enforce private access for the log bucket
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning for the log bucket to prevent accidental deletion or modification
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable server-side encryption for the log bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # S3 managed keys are sufficient for log buckets
    }
  }
}

# Secure S3 bucket for application data
resource "aws_s3_bucket" "secure_bucket" {
  bucket = "my-secure-application-data-bucket-example"

  tags = {
    Name        = "s3-secure-bucket"
    Environment = "production"
  }
}

# Enable versioning to protect against accidental data deletion or overwrites
resource "aws_s3_bucket_versioning" "secure_bucket_versioning" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Apply server-side encryption using the customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket_sse" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS API calls and cost
  }
}

# Block all public access to the S3 bucket
resource "aws_s3_bucket_public_access_block" "secure_bucket_pab" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable access logging for security monitoring and auditing
resource "aws_s3_bucket_logging" "secure_bucket_logging" {
  bucket = aws_s3_bucket.secure_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Enforce encryption in transit by denying any non-HTTPS requests
resource "aws_s3_bucket_policy" "enforce_tls_policy" {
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

# Configure backup and retention policies via lifecycle rules
resource "aws_s3_bucket_lifecycle_configuration" "secure_bucket_lifecycle" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    id     = "log"
    status = "Enabled"

    # Transition noncurrent versions to a cheaper storage class after 30 days
    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }

    # Expire noncurrent versions after 365 days
    noncurrent_version_expiration {
      noncurrent_days = 365
    }

    # Expire incomplete multipart uploads after 7 days
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
