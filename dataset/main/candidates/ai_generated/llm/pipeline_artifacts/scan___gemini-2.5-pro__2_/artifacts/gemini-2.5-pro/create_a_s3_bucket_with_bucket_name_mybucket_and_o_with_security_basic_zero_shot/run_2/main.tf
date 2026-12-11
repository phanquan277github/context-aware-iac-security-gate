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
  region = "us-east-1"
}

# Use a random suffix to ensure the S3 bucket name is globally unique
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# KMS Key for S3 bucket encryption
# Using a customer-managed key provides more control over the encryption process.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the primary S3 bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-primary-bucket-key"
    Environment = "production"
  }
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3-primary-bucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket for storing access logs from the primary bucket
# This bucket also has strict security controls applied.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "mybucket-logs-${random_string.suffix.result}"

  tags = {
    Name        = "mybucket-logs"
    Environment = "production"
  }
}

# Security Control: Enable versioning on the log bucket to preserve log integrity.
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Block all public access for the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption for the log bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Lifecycle policy to transition and eventually expire old logs.
resource "aws_s3_bucket_lifecycle_configuration" "log_bucket_lifecycle" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    id     = "log-archive-and-delete"
    status = "Enabled"

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 90
      storage_class = "GLACIER_IR"
    }

    expiration {
      days = 365
    }
  }
}

# --- Primary S3 Bucket ---

resource "aws_s3_bucket" "main" {
  # Note: S3 bucket names must be globally unique.
  # If "mybucket" is taken, this will fail. Consider adding a random suffix.
  bucket = "mybucket-${random_string.suffix.result}"

  # Security Control: Enable Object Lock. This must be done at bucket creation.
  object_lock_enabled = true

  tags = {
    Name        = "mybucket"
    Environment = "production"
  }
}

# Security Control: Enable versioning, which is a prerequisite for Object Lock.
resource "aws_s3_bucket_versioning" "main_versioning" {
  bucket = aws_s3_bucket.main.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Block all public access settings.
# This is a critical security measure to prevent accidental data exposure.
resource "aws_s3_bucket_public_access_block" "main_pab" {
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable and configure server-side access logging.
resource "aws_s3_bucket_logging" "main_logging" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Security Control: Enforce encryption at rest using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "main_sse" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enforce encryption in transit by denying non-HTTPS requests.
resource "aws_s3_bucket_policy" "main_policy" {
  bucket = aws_s3_bucket.main.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
    ]
  })
}

# Main request: Configure the Object Lock settings for the bucket.
resource "aws_s3_bucket_object_lock_configuration" "main_object_lock" {
  bucket = aws_s3_bucket.main.id

  rule {
    default_retention {
      mode = "COMPLIANCE" # Use COMPLIANCE for strongest immutability; GOVERNANCE allows override with special permissions.
      days = 30           # Objects will be locked for 30 days by default.
    }
  }

  # Ensure versioning is enabled before applying object lock configuration.
  depends_on = [aws_s3_bucket_versioning.main_versioning]
}
