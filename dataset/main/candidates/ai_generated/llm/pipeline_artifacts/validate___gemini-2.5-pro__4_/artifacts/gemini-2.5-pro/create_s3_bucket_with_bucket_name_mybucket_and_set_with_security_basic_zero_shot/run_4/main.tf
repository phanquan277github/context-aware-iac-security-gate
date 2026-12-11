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

# Use a random suffix to ensure global uniqueness for S3 bucket names
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# Common tags for resource identification and cost allocation
locals {
  common_tags = {
    Terraform   = "true"
    Environment = "production"
    Project     = "secure-s3-deployment"
  }
}

################################################################################
# KMS Customer-Managed Key for S3 Bucket Encryption
################################################################################

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the main S3 bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation

  tags = local.common_tags
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3/main-bucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

################################################################################
# S3 Bucket for Access Logs (as a security best practice)
################################################################################

resource "aws_s3_bucket" "log_bucket" {
  # NOTE: Bucket names must be globally unique. User-provided name is modified.
  bucket = "mybucket-logs-${random_string.suffix.result}"

  tags = local.common_tags
}

# Block all public access for the log bucket
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning on the log bucket to prevent accidental deletion/modification
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enforce server-side encryption for the log bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # SSE-S3 is sufficient and recommended for log buckets
    }
  }
}

# Set ownership controls for the log bucket, disabling ACLs as a modern best practice.
resource "aws_s3_bucket_ownership_controls" "log_bucket_oc" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

################################################################################
# Main S3 Bucket with Security Controls
################################################################################

resource "aws_s3_bucket" "main" {
  # NOTE: The requested bucket name "mybucket" is not globally unique.
  # A random suffix has been added to ensure successful deployment.
  bucket = "mybucket-${random_string.suffix.result}"

  tags = local.common_tags
}

# Security Control: Enable versioning to protect against accidental data deletion or modification.
resource "aws_s3_bucket_versioning" "main_versioning" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable server-side encryption using a customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "main_sse" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS costs by using a bucket-level key
  }
}

# Security Control: Block all public access to the bucket.
resource "aws_s3_bucket_public_access_block" "main_pab" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable access logging for audit and security analysis.
resource "aws_s3_bucket_logging" "main_logging" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/"
}

# Ownership Control as requested by the user.
# NOTE: The modern security recommendation is "BucketOwnerEnforced", which disables ACLs.
# "BucketOwnerPreferred" is implemented here as per the specific request.
resource "aws_s3_bucket_ownership_controls" "main_oc" {
  bucket = aws_s3_bucket.main.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# ACL resource as requested by the user.
# This sets the canned ACL to 'private'.
# The explicit dependency is added as requested to ensure ownership controls are set first.
resource "aws_s3_bucket_acl" "main_acl" {
  depends_on = [aws_s3_bucket_ownership_controls.main_oc]

  bucket = aws_s3_bucket.main.id
  acl    = "private"
}

# Security Control: Attach a bucket policy to enforce encryption in transit (HTTPS/TLS).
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

# Security Control: Configure lifecycle rules for backups and cost management.
resource "aws_s3_bucket_lifecycle_configuration" "main_lifecycle" {
  bucket = aws_s3_bucket.main.id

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
    id     = "clean-up-non-current-versions"
    status = "Enabled"

    # Clean up versions that are not the latest after 90 days
    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    # Clean up incomplete multipart uploads after 7 days
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
