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

# S3 bucket with object lock enabled
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  # Object lock must be enabled at bucket creation time
  object_lock_enabled = true

  tags = {
    Name        = "mybucket"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Block all public access - security best practice
resource "aws_s3_bucket_public_access_block" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning - required for object lock and security best practice
resource "aws_s3_bucket_versioning" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption with customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Object lock configuration with governance mode
resource "aws_s3_bucket_object_lock_configuration" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  # Using versioning expectation to ensure versioning is enabled first
  depends_on = [aws_s3_bucket_versioning.mybucket]

  rule {
    default_retention {
      # Governance mode allows users with specific permissions to override
      # Use COMPLIANCE mode for stricter immutability requirements
      mode = "GOVERNANCE"
      days = 30
    }
  }
}

# Enable access logging for audit and compliance
resource "aws_s3_bucket" "logging_bucket" {
  bucket = "mybucket-access-logs"

  tags = {
    Name        = "mybucket-access-logs"
    Environment = "production"
    ManagedBy   = "terraform"
    Purpose     = "access-logging"
  }
}

resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Lifecycle policy for logging bucket
resource "aws_s3_bucket_lifecycle_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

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

# S3 bucket logging configuration
resource "aws_s3_bucket_logging" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "logs/"
}

# Enforce SSL/TLS for bucket access
resource "aws_s3_bucket_policy" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceSSLOnly"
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

  depends_on = [aws_s3_bucket_public_access_block.mybucket]
}
