terraform {
  required_version = ">= 1.3"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# A secure, private bucket to store access logs
resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-secure-s3-access-logs-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name        = "S3 Log Bucket"
    Environment = "Security"
  }
}

# Block all public access for the log bucket
resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning for the log bucket to prevent accidental deletion of logs
resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enforce server-side encryption for the log bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# KMS Customer-Managed Key for S3 bucket encryption
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket my_bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-my-bucket-key"
    Environment = "Production"
  }
}

# The main S3 bucket
resource "aws_s3_bucket" "main" {
  bucket = "my-bucket-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.name}"

  tags = {
    Name        = "my_bucket"
    Environment = "Production"
  }
}

# Block all public access settings for the main bucket
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable server-side encryption using the customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Enable versioning to protect against accidental data deletion or modification
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable access logging for security and auditing
resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# S3 bucket policy to deny access from a specific IP and enforce encryption in transit
resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenySpecificIpAndRequireTLS"
    Statement = [
      {
        # This statement explicitly denies all S3 actions from the specified IP address.
        # NOTE: Replace '203.0.113.1/32' with the actual IP address you want to block.
        Sid       = "DenyAccessFromSpecificIp"
        Effect    = "Deny"
        Principal = "*" # This principal is safe in a Deny statement with a condition.
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*"
        ]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = "203.0.113.1/32"
          }
        }
      },
      {
        # This security-first statement denies any requests that are not sent over HTTPS (TLS).
        Sid       = "EnforceTLSAccess"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*"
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
