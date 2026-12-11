terraform {
  required_version = ">= 1.3"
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

# Use a random suffix to ensure S3 bucket names are globally unique
resource "random_pet" "suffix" {
  length = 2
}

# Create a customer-managed KMS key for S3 bucket encryption
# This provides more control and auditability than AWS-managed keys.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name        = "s3-encryption-key"
    Environment = "example"
  }
}

# S3 bucket for storing access logs
# This bucket is configured with strict security controls.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "example-access-logs-${random_pet.suffix.id}"

  tags = {
    Name        = "example-access-logs"
    Environment = "example"
  }
}

# Enforce encryption at rest for the log bucket using our customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_encryption" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Block all public access to the log bucket
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning on the log bucket to protect against accidental deletion or modification
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Manage object ownership and disable ACLs for the log bucket (security best practice)
resource "aws_s3_bucket_ownership_controls" "log_bucket_ownership" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Apply a least-privilege resource policy to the log bucket
# This allows the S3 logging service to write logs from the source bucket.
resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id

  # The aws_s3_bucket_ownership_controls must be applied before the policy
  depends_on = [aws_s3_bucket_ownership_controls.log_bucket_ownership]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Enforce encryption in transit by denying insecure HTTP requests
        Sid    = "DenyIncorrectEncryptionHeader"
        Effect = "Deny"
        Principal = {
          AWS = "*"
        }
        Action = "s3:PutObject"
        Resource = [
          "${aws_s3_bucket.log_bucket.arn}/*",
        ]
        Condition = {
          "StringNotEquals" = {
            "s3:x-amz-server-side-encryption" = "aws:kms"
          }
        }
      },
      {
        # Enforce encryption in transit by denying unencrypted connections
        Sid    = "DenyUnEncryptedObjectUploads"
        Effect = "Deny"
        Principal = {
          AWS = "*"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.log_bucket.arn}/*"
        Condition = {
          "Bool" = {
            "aws:SecureTransport" = "false"
          }
        }
      },
      {
        # Grant S3 logging service principal PutObject permissions
        Sid       = "S3ServerAccessLogs"
        Effect    = "Allow"
        Principal = { "Service" : "logging.s3.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.log_bucket.arn}/log/*"
        Condition = {
          # Restrict to only allow logs from our specific primary bucket
          "ArnLike" = {
            "aws:SourceArn" = aws_s3_bucket.primary_bucket.arn
          }
          "StringEquals" = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# Add a lifecycle rule to the log bucket to transition and expire old logs
resource "aws_s3_bucket_lifecycle_configuration" "log_bucket_lifecycle" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    # Prefix must match the logging configuration
    filter {
      prefix = "log/"
    }

    transition {
      days          = 30
      storage_class = "STANDARD_IA" # Transition to Infrequent Access after 30 days
    }

    transition {
      days          = 90
      storage_class = "GLACIER_IR" # Transition to Glacier Instant Retrieval after 90 days
    }

    expiration {
      days = 365 # Expire (delete) logs after one year
    }
  }
}


# Primary S3 bucket to be logged
resource "aws_s3_bucket" "primary_bucket" {
  bucket = "example-primary-data-${random_pet.suffix.id}"

  tags = {
    Name        = "example-primary-data"
    Environment = "example"
  }
}

# Enforce encryption at rest for the primary bucket using the same KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_encryption" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Block all public access to the primary bucket
resource "aws_s3_bucket_public_access_block" "primary_bucket_pab" {
  bucket = aws_s3_bucket.primary_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning on the primary bucket to protect against accidental data loss
resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  bucket = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Manage object ownership and disable ACLs for the primary bucket
resource "aws_s3_bucket_ownership_controls" "primary_bucket_ownership" {
  bucket = aws_s3_bucket.primary_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Configure server access logging for the primary bucket
# Logs will be delivered to the log_bucket with the specified prefix.
resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Data source to get the current AWS account ID for use in policies
data "aws_caller_identity" "current" {}
