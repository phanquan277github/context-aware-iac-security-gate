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

# Data source for current AWS account ID
data "aws_caller_identity" "current" {}

# KMS key for encrypting the primary S3 bucket
resource "aws_kms_key" "primary_bucket_key" {
  description             = "KMS key for primary S3 bucket encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      }
    ]
  })

  tags = {
    Name        = "primary-bucket-kms-key"
    Purpose     = "S3 bucket encryption"
    Environment = "production"
  }
}

resource "aws_kms_alias" "primary_bucket_key_alias" {
  name          = "alias/primary-bucket-key"
  target_key_id = aws_kms_key.primary_bucket_key.key_id
}

# KMS key for encrypting the logging S3 bucket
resource "aws_kms_key" "logging_bucket_key" {
  description             = "KMS key for logging S3 bucket encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        # Allow S3 logging service to use this key
        Sid    = "Allow S3 Logging Service"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action = [
          "kms:GenerateDataKey*",
          "kms:Decrypt"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })

  tags = {
    Name        = "logging-bucket-kms-key"
    Purpose     = "S3 logging bucket encryption"
    Environment = "production"
  }
}

resource "aws_kms_alias" "logging_bucket_key_alias" {
  name          = "alias/logging-bucket-key"
  target_key_id = aws_kms_key.logging_bucket_key.key_id
}

# Logging S3 bucket (created first as it's required by the primary bucket)
resource "aws_s3_bucket" "logging_bucket" {
  bucket = "secure-logging-bucket-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name        = "secure-logging-bucket"
    Purpose     = "S3 access logging"
    Environment = "production"
  }
}

# Enable versioning for logging bucket - security best practice for audit trail
resource "aws_s3_bucket_versioning" "logging_bucket_versioning" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption for logging bucket using KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket_encryption" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.logging_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Block all public access to logging bucket
resource "aws_s3_bucket_public_access_block" "logging_bucket_public_access_block" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Bucket policy for logging bucket - allows S3 logging service to write logs
resource "aws_s3_bucket_policy" "logging_bucket_policy" {
  bucket = aws_s3_bucket.logging_bucket.id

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
        Resource = "${aws_s3_bucket.logging_bucket.arn}/log/*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.primary_bucket.arn
          }
        }
      },
      {
        # Enforce SSL/TLS for all requests
        Sid       = "EnforceSSLOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.logging_bucket.arn,
          "${aws_s3_bucket.logging_bucket.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.logging_bucket_public_access_block]
}

# Lifecycle rule for logging bucket to manage log retention
resource "aws_s3_bucket_lifecycle_configuration" "logging_bucket_lifecycle" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    filter {
      prefix = "log/"
    }

    # Transition to cheaper storage after 30 days
    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    # Move to Glacier after 90 days
    transition {
      days          = 90
      storage_class = "GLACIER"
    }

    # Delete logs after 365 days (adjust based on compliance requirements)
    expiration {
      days = 365
    }

    # Clean up old versions
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# Primary S3 bucket
resource "aws_s3_bucket" "primary_bucket" {
  bucket = "secure-primary-bucket-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name        = "secure-primary-bucket"
    Purpose     = "Primary data storage"
    Environment = "production"
  }
}

# Enable versioning for primary bucket - security best practice
resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  bucket = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption for primary bucket using KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_encryption" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Block all public access to primary bucket
resource "aws_s3_bucket_public_access_block" "primary_bucket_public_access_block" {
  bucket = aws_s3_bucket.primary_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Bucket policy for primary bucket - enforce SSL and deny insecure access
resource "aws_s3_bucket_policy" "primary_bucket_policy" {
  bucket = aws_s3_bucket.primary_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Enforce SSL/TLS for all requests
        Sid       = "EnforceSSLOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.primary_bucket.arn,
          "${aws_s3_bucket.primary_bucket.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.primary_bucket_public_access_block]
}

# Configure logging for primary bucket - logs stored in logging bucket with "log/" prefix
resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/"

  depends_on = [
    aws_s3_bucket_policy.logging_bucket_policy
  ]
}

# Lifecycle rule for primary bucket
resource "aws_s3_bucket_lifecycle_configuration" "primary_bucket_lifecycle" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    id     = "noncurrent-version-cleanup"
    status = "Enabled"

    filter {}

    # Clean up old versions after 90 days
    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    # Abort incomplete multipart uploads after 7 days
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
