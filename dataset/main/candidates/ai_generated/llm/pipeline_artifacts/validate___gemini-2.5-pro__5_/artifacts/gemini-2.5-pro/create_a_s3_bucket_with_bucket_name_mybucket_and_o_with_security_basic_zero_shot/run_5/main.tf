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

# Use a random suffix to ensure global uniqueness for S3 bucket names
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# KMS Customer-Managed Key for S3 encryption at rest
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name = "s3-encryption-key"
  }
}

# Alias for the KMS key for easier management
resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3/mybucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket for storing access logs, with its own security controls
resource "aws_s3_bucket" "log_bucket" {
  bucket = "mybucket-logs-${random_string.suffix.result}"

  tags = {
    Name = "mybucket-logs"
  }
}

# Enforce secure configuration for the log bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # S3 managed keys are sufficient and recommended for log buckets
    }
  }
}

# Block all public access for the log bucket
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning for the log bucket
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Allow S3 logging service to write to the log bucket
resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3ServerAccessLogsPolicy"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.log_bucket.arn}/*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.main_bucket.arn
          }
        }
      }
    ]
  })
}

# Main S3 bucket for application data
resource "aws_s3_bucket" "main_bucket" {
  # NOTE: The requested bucket name "mybucket" is likely taken.
  # A random suffix is appended to ensure global uniqueness.
  bucket = "mybucket-${random_string.suffix.result}"

  # Enable Object Lock. This can only be done at bucket creation.
  # This requires versioning to be enabled on the bucket.
  object_lock_enabled = true

  tags = {
    Name = "mybucket-main"
  }
}

# Enable versioning, which is a prerequisite for Object Lock
resource "aws_s3_bucket_versioning" "main_bucket_versioning" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Configure the bucket's Object Lock settings
resource "aws_s3_bucket_object_lock_configuration" "main_bucket_object_lock" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    default_retention {
      mode = "GOVERNANCE" # Or COMPLIANCE
      days = 30           # Or years
    }
  }
}

# Enable server-side encryption using the customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket_sse" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS API costs
  }
}

# Block all public access configurations for the main bucket
resource "aws_s3_bucket_public_access_block" "main_bucket_pab" {
  bucket = aws_s3_bucket.main_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable access logging for the main bucket
resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Resource-based policy to enforce encryption in transit (require TLS)
resource "aws_s3_bucket_policy" "main_bucket_policy" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowSSLRequestsOnly"
        Effect = "Deny"
        # The wildcard principal is safe here as the condition, not the principal, enforces security
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main_bucket.arn,
          "${aws_s3_bucket.main_bucket.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

data "aws_caller_identity" "current" {}
