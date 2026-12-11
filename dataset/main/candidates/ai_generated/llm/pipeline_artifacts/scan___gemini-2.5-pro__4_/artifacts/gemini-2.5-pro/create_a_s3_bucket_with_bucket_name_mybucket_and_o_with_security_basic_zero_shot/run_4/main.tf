terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# Use a random suffix to ensure the S3 bucket name is globally unique.
# The user's requested name "mybucket" is guaranteed to be taken.
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# KMS Customer-Managed Key (CMK) for encrypting S3 bucket objects.
# Using a CMK provides more granular control over data access and key rotation.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the primary S3 bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name = "s3-primary-bucket-key"
  }
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3-primary-bucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket for storing access logs from the primary bucket.
# This bucket is also configured with security best practices.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-secure-app-logs-${random_string.suffix.result}"
}

# Enforce encryption at rest for the log bucket using an AWS-managed key.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_encryption" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Block all public access to the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning on the log bucket to prevent accidental deletion of logs.
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Grant the S3 logging service principal permission to write logs to the log bucket.
resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "S3ServerAccessLogsPolicy"
        Effect    = "Allow"
        Principal = { Service = "logging.s3.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.log_bucket.arn}/*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.primary_bucket.arn
          }
        }
      }
    ]
  })
}

# The primary S3 bucket requested by the user.
resource "aws_s3_bucket" "primary_bucket" {
  # NOTE: The bucket name has been modified to ensure global uniqueness.
  bucket = "mybucket-${random_string.suffix.result}"

  # Enable Object Lock. This must be done at bucket creation and cannot be changed.
  object_lock_enabled = true

  tags = {
    Name        = "mybucket-primary"
    Environment = "production"
  }
}

# Enable versioning on the primary bucket. This is a prerequisite for Object Lock.
resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  bucket = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable encryption at rest using the dedicated customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_encryption" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS API call costs
  }
}

# Block all public access to the primary bucket. This is a critical security control.
resource "aws_s3_bucket_public_access_block" "primary_bucket_pab" {
  bucket                  = aws_s3_bucket.primary_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Configure server access logging for the primary bucket.
resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Bucket policy to enforce encryption in transit by denying insecure HTTP requests.
resource "aws_s3_bucket_policy" "primary_bucket_policy" {
  bucket = aws_s3_bucket.primary_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = [
          aws_s3_bucket.primary_bucket.arn,
          "${aws_s3_bucket.primary_bucket.arn}/*",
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

# Configure the Object Lock settings for the primary bucket.
# This must be a separate resource from the bucket itself.
resource "aws_s3_bucket_object_lock_configuration" "primary_bucket_object_lock" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    default_retention {
      mode = "GOVERNANCE" # or COMPLIANCE
      days = 30           # Objects will be locked for 30 days by default
    }
  }

  # Ensure versioning is enabled before applying object lock configuration.
  depends_on = [aws_s3_bucket_versioning.primary_bucket_versioning]
}
