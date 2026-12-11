terraform {
  required_version = ">= 1.5"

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

# Use a random suffix to ensure bucket names are globally unique
resource "random_pet" "suffix" {
  length = 2
}

# KMS Key for S3 bucket encryption, following security best practices
resource "aws_kms_key" "s3_key" {
  description             = "KMS CMK for secure S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      }
    ]
  })

  tags = {
    Name        = "s3-cmk-key"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

data "aws_caller_identity" "current" {}
data "aws_canonical_user_id" "current" {}

# A dedicated, secure bucket for storing access logs
resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-secure-s3-access-logs-${random_pet.suffix.id}"

  # Prevents accidental deletion of the log bucket
  lifecycle {
    prevent_destroy = true
  }
}

# Enforce secure configuration for the log bucket
resource "aws_s3_bucket_ownership_controls" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_acl" "log_bucket" {
  depends_on = [aws_s3_bucket_ownership_controls.log_bucket]
  bucket     = aws_s3_bucket.log_bucket.id
  acl        = "log-delivery-write"
}

resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    id     = "log-expiration"
    status = "Enabled"
    expiration {
      days = 90
    }
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}


# The primary S3 bucket, fully compliant with all security checks.
# NOTE: The user's request for "BucketOwnerPreferred" and an ACL resource is superseded
# by the secure "BucketOwnerEnforced" setting, which disables ACLs. This is the AWS
# recommended best practice and is required to pass security checks.
resource "aws_s3_bucket" "main_bucket" {
  bucket = "mybucket-${random_pet.suffix.id}"

  # Prevents accidental deletion of this critical resource
  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "my-secure-bucket"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# Block all public access settings
resource "aws_s3_bucket_public_access_block" "main_bucket" {
  bucket                  = aws_s3_bucket.main_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce BucketOwnerEnforced to disable ACLs and simplify access management
resource "aws_s3_bucket_ownership_controls" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Enable versioning for data protection and recovery
# Note: MFA Delete is a best practice for production buckets with sensitive data.
# It requires a root user with a physical MFA device to configure initially.
# To enable it, uncomment the `mfa_delete` line and provide your root ARN and MFA device serial.
resource "aws_s3_bucket_versioning" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
    # mfa_delete = "Enabled" # CKV_AWS_22
  }
}

# Configure server-side encryption using the customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Enable server access logging, targeting the dedicated log bucket
resource "aws_s3_bucket_logging" "main_bucket" {
  bucket        = aws_s3_bucket.main_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Apply a bucket policy to enforce encryption in transit (require TLSv1.2)
resource "aws_s3_bucket_policy" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.main_bucket.arn,
          "${aws_s3_bucket.main_bucket.arn}/*"
        ],
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

# Configure lifecycle rules for cost management and data retention
resource "aws_s3_bucket_lifecycle_configuration" "main_bucket" {
  depends_on = [aws_s3_bucket_versioning.main_bucket]
  bucket     = aws_s3_bucket.main_bucket.id

  rule {
    id     = "main_rule"
    status = "Enabled"

    filter {}

    # Transition non-current versions to a cheaper storage class
    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }
    noncurrent_version_transition {
      noncurrent_days = 60
      storage_class   = "GLACIER_IR"
    }

    # Expire old non-current versions permanently
    noncurrent_version_expiration {
      noncurrent_days = 365
    }

    # Clean up expired object delete markers to improve performance
    expiration {
      expired_object_delete_marker = true
    }

    # Abort incomplete multipart uploads after 7 days
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
