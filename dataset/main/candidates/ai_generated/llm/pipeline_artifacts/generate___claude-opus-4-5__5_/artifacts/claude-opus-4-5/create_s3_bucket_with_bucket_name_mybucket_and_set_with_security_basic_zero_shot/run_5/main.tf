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
resource "aws_s3_bucket_versioning" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable server-side encryption with AWS KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
    }
    bucket_key_enabled = true
  }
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

resource "aws_kms_alias" "s3_bucket_key" {
  name          = "alias/mybucket-s3-key"
  target_key_id = aws_kms_key.s3_bucket_key.key_id
}

# Block all public access to the bucket
resource "aws_s3_bucket_public_access_block" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Set ownership control to bucket owner preferred
resource "aws_s3_bucket_ownership_controls" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }

  depends_on = [aws_s3_bucket_public_access_block.mybucket]
}

# ACL resource that depends on ownership control and makes bucket private
resource "aws_s3_bucket_acl" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"

  depends_on = [aws_s3_bucket_ownership_controls.mybucket]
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

resource "aws_s3_bucket_versioning" "mybucket_logs" {
  bucket = aws_s3_bucket.mybucket_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "mybucket_logs" {
  bucket = aws_s3_bucket.mybucket_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "mybucket_logs" {
  bucket = aws_s3_bucket.mybucket_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "mybucket_logs" {
  bucket = aws_s3_bucket.mybucket_logs.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }

  depends_on = [aws_s3_bucket_public_access_block.mybucket_logs]
}

resource "aws_s3_bucket_acl" "mybucket_logs" {
  bucket = aws_s3_bucket.mybucket_logs.id
  acl    = "log-delivery-write"

  depends_on = [aws_s3_bucket_ownership_controls.mybucket_logs]
}

resource "aws_s3_bucket_logging" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  target_bucket = aws_s3_bucket.mybucket_logs.id
  target_prefix = "access-logs/"
}

# Lifecycle rule for log retention
resource "aws_s3_bucket_lifecycle_configuration" "mybucket_logs" {
  bucket = aws_s3_bucket.mybucket_logs.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    expiration {
      days = 90
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}
