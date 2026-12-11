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

# S3 bucket with object lock enabled (must be enabled at bucket creation)
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  # Object lock must be enabled at bucket creation
  object_lock_enabled = true

  # Prevent accidental deletion
  force_destroy = false

  tags = {
    Name        = "mybucket"
    Environment = "production"
    ManagedBy   = "terraform"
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

# Enable versioning - required for object lock and security best practice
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
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Object lock configuration - governance mode allows deletion with special permissions
# Use compliance mode for stricter immutability requirements
resource "aws_s3_bucket_object_lock_configuration" "mybucket_object_lock_config" {
  bucket = aws_s3_bucket.mybucket.id

  # Depends on versioning being enabled
  depends_on = [aws_s3_bucket_versioning.mybucket_versioning]

  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = 30
    }
  }
}

# Enable access logging for audit trail
resource "aws_s3_bucket" "mybucket_logs" {
  bucket = "mybucket-access-logs"

  force_destroy = false

  tags = {
    Name        = "mybucket-access-logs"
    Environment = "production"
    ManagedBy   = "terraform"
    Purpose     = "access-logging"
  }
}

resource "aws_s3_bucket_public_access_block" "mybucket_logs_public_access_block" {
  bucket = aws_s3_bucket.mybucket_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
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
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Lifecycle policy for log retention
resource "aws_s3_bucket_lifecycle_configuration" "mybucket_logs_lifecycle" {
  bucket = aws_s3_bucket.mybucket_logs.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 180
      storage_class = "GLACIER"
    }

    expiration {
      days = 365
    }
  }
}

# Configure access logging for the main bucket
resource "aws_s3_bucket_logging" "mybucket_logging" {
  bucket = aws_s3_bucket.mybucket.id

  target_bucket = aws_s3_bucket.mybucket_logs.id
  target_prefix = "access-logs/"
}

# Bucket policy to enforce secure transport (HTTPS only)
resource "aws_s3_bucket_policy" "mybucket_policy" {
  bucket = aws_s3_bucket.mybucket.id

  # Ensure public access block is applied first
  depends_on = [aws_s3_bucket_public_access_block.mybucket_public_access_block]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyInsecureTransport"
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
      },
      {
        Sid       = "DenyIncorrectEncryptionHeader"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.mybucket.arn}/*"
        Condition = {
          StringNotEquals = {
            "s3:x-amz-server-side-encryption" = "aws:kms"
          }
        }
      }
    ]
  })
}
