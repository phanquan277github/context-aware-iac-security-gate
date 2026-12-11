terraform {
  required_version = ">= 1.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# KMS key for S3 bucket encryption
resource "aws_kms_key" "s3_bucket_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  tags = {
    Name        = "mybucket-kms-key"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

resource "aws_kms_alias" "s3_bucket_key_alias" {
  name          = "alias/mybucket-key"
  target_key_id = aws_kms_key.s3_bucket_key.key_id
}

# S3 bucket with object lock enabled - must be set at bucket creation time
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  # Object lock must be enabled at bucket creation and cannot be changed later
  object_lock_enabled = true

  tags = {
    Name        = "mybucket"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Enable versioning - required for object lock
resource "aws_s3_bucket_versioning" "mybucket_versioning" {
  bucket = aws_s3_bucket.mybucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption with KMS customer-managed key
resource "aws_s3_bucket_server_side_encryption_configuration" "mybucket_encryption" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
    }
    bucket_key_enabled = true
  }
}

# Block all public access - security best practice
resource "aws_s3_bucket_public_access_block" "mybucket_public_access_block" {
  bucket = aws_s3_bucket.mybucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Object lock configuration with governance mode
resource "aws_s3_bucket_object_lock_configuration" "mybucket_object_lock" {
  bucket = aws_s3_bucket.mybucket.id

  # Depends on versioning being enabled
  depends_on = [aws_s3_bucket_versioning.mybucket_versioning]

  rule {
    default_retention {
      # Governance mode allows users with specific permissions to override
      # Use COMPLIANCE mode for stricter immutability requirements
      mode = "GOVERNANCE"
      days = 30
    }
  }
}

# Enable access logging for audit purposes
resource "aws_s3_bucket" "mybucket_logs" {
  bucket = "mybucket-access-logs"

  tags = {
    Name        = "mybucket-access-logs"
    Environment = "production"
    ManagedBy   = "terraform"
    Purpose     = "S3 access logging"
  }
}

resource "aws_s3_bucket_versioning" "mybucket_logs_versioning" {
  bucket = aws_s3_bucket.mybucket_logs.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "mybucket_logs_encryption" {
  bucket = aws_s3_bucket.mybucket_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "mybucket_logs_public_access_block" {
  bucket = aws_s3_bucket.mybucket_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Logging bucket policy to allow S3 log delivery
resource "aws_s3_bucket_policy" "mybucket_logs_policy" {
  bucket = aws_s3_bucket.mybucket_logs.id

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
        Resource = "${aws_s3_bucket.mybucket_logs.arn}/*"
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.mybucket.arn
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

data "aws_caller_identity" "current" {}

# Enable access logging on the main bucket
resource "aws_s3_bucket_logging" "mybucket_logging" {
  bucket = aws_s3_bucket.mybucket.id

  target_bucket = aws_s3_bucket.mybucket_logs.id
  target_prefix = "access-logs/"
}

# Bucket policy enforcing secure transport (HTTPS only)
resource "aws_s3_bucket_policy" "mybucket_policy" {
  bucket = aws_s3_bucket.mybucket.id

  # Ensure public access block is in place before applying policy
  depends_on = [aws_s3_bucket_public_access_block.mybucket_public_access_block]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceSecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.mybucket.arn,
          "${aws_s3_bucket.mybucket.arn}/*"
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

# Lifecycle configuration for cost management
resource "aws_s3_bucket_lifecycle_configuration" "mybucket_lifecycle" {
  bucket = aws_s3_bucket.mybucket.id

  # Depends on versioning being enabled
  depends_on = [aws_s3_bucket_versioning.mybucket_versioning]

  rule {
    id     = "transition-to-glacier"
    status = "Enabled"

    transition {
      days          = 90
      storage_class = "GLACIER"
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "GLACIER"
    }
  }
}
