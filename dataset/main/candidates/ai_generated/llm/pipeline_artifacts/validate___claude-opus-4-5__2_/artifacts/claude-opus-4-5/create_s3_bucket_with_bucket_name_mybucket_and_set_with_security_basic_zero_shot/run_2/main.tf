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

# S3 bucket with security-first configurations
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  tags = {
    Name        = "mybucket"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Enable versioning for data protection and recovery
resource "aws_s3_bucket_versioning" "mybucket_versioning" {
  bucket = aws_s3_bucket.mybucket.id
  versioning_configuration {
    status = "Enabled"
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

# Enable server-side encryption with AWS KMS
resource "aws_kms_key" "mybucket_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  tags = {
    Name        = "mybucket-kms-key"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

resource "aws_kms_alias" "mybucket_key_alias" {
  name          = "alias/mybucket-key"
  target_key_id = aws_kms_key.mybucket_key.key_id
}

resource "aws_s3_bucket_server_side_encryption_configuration" "mybucket_encryption" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.mybucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Enable access logging for audit trail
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

resource "aws_s3_bucket_public_access_block" "mybucket_logs_public_access_block" {
  bucket = aws_s3_bucket.mybucket_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "mybucket_logs_encryption" {
  bucket = aws_s3_bucket.mybucket_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_logging" "mybucket_logging" {
  bucket = aws_s3_bucket.mybucket.id

  target_bucket = aws_s3_bucket.mybucket_logs.id
  target_prefix = "logs/"
}

# Ownership controls - BucketOwnerPreferred as requested
resource "aws_s3_bucket_ownership_controls" "mybucket_ownership" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }

  depends_on = [aws_s3_bucket_public_access_block.mybucket_public_access_block]
}

# ACL set to private - depends on ownership controls as requested
# Note: Using ACLs is generally discouraged in favor of bucket policies for access control
resource "aws_s3_bucket_acl" "mybucket_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"

  depends_on = [aws_s3_bucket_ownership_controls.mybucket_ownership]
}

# Bucket policy to enforce secure transport (HTTPS only)
resource "aws_s3_bucket_policy" "mybucket_policy" {
  bucket = aws_s3_bucket.mybucket.id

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

  depends_on = [aws_s3_bucket_public_access_block.mybucket_public_access_block]
}

# Lifecycle configuration for cost optimization and data management
resource "aws_s3_bucket_lifecycle_configuration" "mybucket_lifecycle" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    id     = "transition-to-intelligent-tiering"
    status = "Enabled"

    transition {
      days          = 30
      storage_class = "INTELLIGENT_TIERING"
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "GLACIER"
    }

    noncurrent_version_expiration {
      noncurrent_days = 365
    }
  }
}
