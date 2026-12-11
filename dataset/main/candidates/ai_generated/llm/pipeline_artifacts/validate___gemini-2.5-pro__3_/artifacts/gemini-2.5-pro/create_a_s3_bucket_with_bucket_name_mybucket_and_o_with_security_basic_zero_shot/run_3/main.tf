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
  region = "us-east-1" # Specify your desired AWS region
}

# Use a random suffix to ensure the S3 bucket name is globally unique
resource "random_pet" "suffix" {
  length = 2
}

# A KMS Customer-Managed Key (CMK) for encrypting S3 bucket objects
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-encryption-key"
    Environment = "production"
  }
}

# Alias for the KMS key for easier reference
resource "aws_kms_alias" "s3_key" {
  name          = "alias/s3-secure-bucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket for storing access logs from the main bucket
resource "aws_s3_bucket" "logs" {
  # Bucket names must be globally unique. A random suffix is appended.
  bucket = "mybucket-access-logs-${random_pet.suffix.id}"
}

# Security: Enforce server-side encryption for the logs bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security: Block all public access to the logs bucket
resource "aws_s3_bucket_public_access_block" "logs" {
  bucket = aws_s3_bucket.logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Versioning is a best practice for logging buckets
resource "aws_s3_bucket_versioning" "logs" {
  bucket = aws_s3_bucket.logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Enforce TLS for all actions on the logs bucket
resource "aws_s3_bucket_policy" "logs" {
  bucket = aws_s3_bucket.logs.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLSTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "${aws_s3_bucket.logs.arn}/*"
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

# The primary S3 bucket with Object Lock enabled
resource "aws_s3_bucket" "main" {
  # Bucket names must be globally unique. The user-provided name is supplemented
  # with a random suffix to avoid deployment conflicts.
  bucket = "mybucket-${random_pet.suffix.id}"

  # Security: Enable Object Lock. This must be done at bucket creation.
  # This action also implicitly enables versioning for the bucket.
  object_lock_enabled = true

  tags = {
    Name        = "my-secure-bucket"
    Environment = "production"
  }
}

# Security: Block all public access to the main bucket
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Explicitly enable versioning, which is required for Object Lock
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Enforce server-side encryption using the dedicated KMS CMK
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security: Enable server access logging for audit and monitoring
resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"
}

# Security: Attach a bucket policy to enforce encryption in transit (TLS)
resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLSTransport"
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

# Resource to configure the Object Lock settings for the bucket
resource "aws_s3_bucket_object_lock_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    default_retention {
      mode  = "COMPLIANCE" # Use COMPLIANCE for strictest retention, or GOVERNANCE for more flexibility
      years = 1            # Specify retention period. Can be days or years.
    }
  }

  # Ensure the bucket is created with object lock enabled before applying this config
  depends_on = [aws_s3_bucket.main]
}
