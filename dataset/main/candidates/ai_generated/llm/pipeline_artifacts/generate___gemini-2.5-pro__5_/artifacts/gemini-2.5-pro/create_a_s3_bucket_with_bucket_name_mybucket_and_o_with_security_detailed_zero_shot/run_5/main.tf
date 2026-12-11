terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
  required_version = ">= 1.5"
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

data "aws_caller_identity" "current" {}

resource "random_pet" "suffix" {
  length = 2
}

# --- KMS Customer Managed Key (CMK) for Encryption ---
# CKV_AWS_35, AVD-AWS-0063: KMS CMK with key rotation enabled.
resource "aws_kms_key" "s3_cmk" {
  description             = "KMS CMK for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid       = "Enable IAM User Permissions",
        Effect    = "Allow",
        Principal = { "AWS" = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root" },
        Action    = "kms:*",
        Resource  = "*"
      }
    ]
  })

  tags = {
    Name        = "s3-cmk-${random_pet.suffix.id}"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "aws_kms_alias" "s3_cmk" {
  name          = "alias/s3-secure-bucket-key-${random_pet.suffix.id}"
  target_key_id = aws_kms_key.s3_cmk.key_id
}

# --- Secure S3 Bucket for Access Logs ---
# This bucket receives logs, so logging is not enabled for itself to prevent a loop.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "mybucket-access-logs-${random_pet.suffix.id}"

  # CKV2_AWS_62: Prevent accidental deletion of S3 buckets
  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "mybucket-access-logs-${random_pet.suffix.id}"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# CKV_AWS_21, AVD-AWS-0094: Enable versioning for the log bucket
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV2_AWS_6, AVD-AWS-0093: Block all public access for the log bucket
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# AVD-AWS-0132: Disable ACLs and enforce bucket owner ownership.
resource "aws_s3_bucket_ownership_controls" "log_bucket_ownership" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086, AVD-AWS-0087, AVD-AWS-0088:
# Enforce server-side encryption using the KMS CMK.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_encryption" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_cmk.arn
    }
    bucket_key_enabled = true
  }
}

# --- Primary S3 Bucket with Object Lock ---
resource "aws_s3_bucket" "main" {
  bucket              = "mybucket-${random_pet.suffix.id}"
  object_lock_enabled = true

  # CKV2_AWS_62: Prevent accidental deletion of S3 buckets
  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "mybucket-${random_pet.suffix.id}"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# CKV_AWS_21, AVD-AWS-0094: Versioning is required for Object Lock
resource "aws_s3_bucket_versioning" "main_versioning" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV2_AWS_6, AVD-AWS-0093: Block all public access for the main bucket
resource "aws_s3_bucket_public_access_block" "main_pab" {
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# AVD-AWS-0132: Disable ACLs and enforce bucket owner ownership.
resource "aws_s3_bucket_ownership_controls" "main_ownership" {
  bucket = aws_s3_bucket.main.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086, AVD-AWS-0087, AVD-AWS-0088:
# Enforce server-side encryption using the KMS CMK.
resource "aws_s3_bucket_server_side_encryption_configuration" "main_encryption" {
  bucket = aws_s3_bucket.main.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_cmk.arn
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_18, AVD-AWS-0089: Enable server access logging
resource "aws_s3_bucket_logging" "main_logging" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "s3-access-logs/"
}

# CKV_AWS_144, AVD-AWS-0090: Enforce encryption in transit (TLS) via bucket policy
resource "aws_s3_bucket_policy" "main_policy" {
  bucket = aws_s3_bucket.main.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLS"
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
      }
    ]
  })
  depends_on = [aws_s3_bucket_public_access_block.main_pab, aws_s3_bucket_ownership_controls.main_ownership]
}

# Required policy on the LOGGING bucket to allow S3 logging service to write objects
resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowS3LoggingService"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.log_bucket.arn}/*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.main.arn
          }
        }
      }
    ]
  })
  depends_on = [aws_s3_bucket_public_access_block.log_bucket_pab, aws_s3_bucket_ownership_controls.log_bucket_ownership]
}

# --- Object Lock Configuration ---
# This resource configures the default retention period for the main bucket.
resource "aws_s3_bucket_object_lock_configuration" "main_object_lock" {
  bucket = aws_s3_bucket.main.id

  rule {
    default_retention {
      mode = "GOVERNANCE" # or "COMPLIANCE"
      days = 30           # Specify retention period
    }
  }

  # Object Lock configuration can only be applied after versioning is enabled.
  depends_on = [aws_s3_bucket_versioning.main_versioning]
}
