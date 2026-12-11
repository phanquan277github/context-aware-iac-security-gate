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

# Use a random suffix to ensure the S3 bucket name is globally unique.
resource "random_pet" "suffix" {
  length = 2
}

# KMS Customer Managed Key (CMK) for S3 bucket encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-encryption-key"
    Environment = "production"
  }
}

# Secure S3 bucket for storing access logs.
resource "aws_s3_bucket" "log_bucket" {
  # Bucket names must be globally unique.
  bucket = "my-secure-access-logs-${random_pet.suffix.id}"

  tags = {
    Name        = "s3-access-log-bucket"
    Environment = "production"
  }
}

# Security control: Enforce server-side encryption for the log bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_encryption" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security control: Block all public access for the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security control: Enable versioning for the log bucket.
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security control: Disable legacy ACLs on the log bucket.
resource "aws_s3_bucket_ownership_controls" "log_bucket_oc" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Security control: Apply a bucket policy to allow the S3 logging service to write logs.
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
            # This must reference the primary bucket's ARN.
            "aws:SourceArn" = aws_s3_bucket.primary_bucket.arn
          }
        }
      },
    ]
  })
  depends_on = [
    aws_s3_bucket_public_access_block.log_bucket_pab,
    aws_s3_bucket_ownership_controls.log_bucket_oc,
  ]
}

data "aws_caller_identity" "current" {}

# The primary S3 bucket with all security controls enabled.
resource "aws_s3_bucket" "primary_bucket" {
  # Bucket names must be globally unique. The user-requested name "mybucket" is appended with a random suffix.
  bucket = "mybucket-${random_pet.suffix.id}"

  tags = {
    Name        = "mybucket-primary"
    Environment = "production"
  }
}

# Security control: Enable versioning to protect against accidental deletion or modification.
resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  bucket = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security control: Enforce encryption at rest using a customer-managed KMS key.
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

# Security control: Block all public access for the primary bucket.
resource "aws_s3_bucket_public_access_block" "primary_bucket_pab" {
  bucket = aws_s3_bucket.primary_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security control: Enable server access logging.
resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Security control: Disable S3 Access Control Lists (ACLs).
# Bucket Owner Enforced is the modern, secure default. It disables ACLs and ensures the bucket owner
# has full control, simplifying access management via IAM policies.
# This replaces the less secure, legacy request for `BucketOwnerPreferred` and an `aws_s3_bucket_acl` resource.
resource "aws_s3_bucket_ownership_controls" "primary_bucket_oc" {
  bucket = aws_s3_bucket.primary_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Security control: Configure a lifecycle policy for backup and retention.
# This example transitions noncurrent (old) versions to Glacier after 90 days
# and expires them after 365 days.
resource "aws_s3_bucket_lifecycle_configuration" "primary_bucket_lifecycle" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    id     = "log"
    status = "Enabled"

    filter {
      prefix = "log/"
    }

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 60
      storage_class = "GLACIER_IR"
    }

    expiration {
      days = 90
    }
  }

  rule {
    id     = "NoncurrentVersionRule"
    status = "Enabled"

    filter {} # Apply to all objects in the bucket

    noncurrent_version_transition {
      noncurrent_days = 90
      storage_class   = "GLACIER"
    }

    noncurrent_version_expiration {
      noncurrent_days = 365
    }
  }
}
