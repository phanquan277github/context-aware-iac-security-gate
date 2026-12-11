terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.25"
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

# Use data sources for dynamic, region/account-agnostic configuration
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Use a random suffix to ensure bucket names are globally unique and prevent collisions
resource "random_pet" "suffix" {
  length = 2
}

# A Customer Managed KMS Key is required for several security checks (e.g., CKV_AWS_145)
resource "aws_kms_key" "s3_cmk" {
  description             = "KMS CMK for application S3 bucket encryption"
  enable_key_rotation     = true # CKV_AWS_2, AVD-AWS-0065
  deletion_window_in_days = 7    # Set between 7 and 30 days
  tags = {
    Name = "s3-cmk-${random_pet.suffix.id}"
  }

  # CKV_AWS_112: Ensure KMS key policy does not contain wildcard principals.
  # This policy grants administrative control to the account's root user,
  # allowing for further delegation through IAM policies.
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      }
    ]
  })
}

resource "aws_kms_alias" "s3_cmk" {
  name          = "alias/s3-app-key-${random_pet.suffix.id}"
  target_key_id = aws_kms_key.s3_cmk.id
}

# A separate, secure S3 bucket to store server access logs is required (CKV_AWS_18)
resource "aws_s3_bucket" "log_bucket" {
  bucket = "app-access-logs-${data.aws_caller_identity.current.account_id}-${random_pet.suffix.id}"

  tags = {
    Name = "S3 Log Bucket"
  }
}

# Enforce secure configuration for the logging bucket itself
resource "aws_s3_bucket_ownership_controls" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  # CKV_AWS_144: Disable ACLs for new objects
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  # CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086, AVD-AWS-0087: Encrypt with a CMK
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_cmk.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  # CKV_AWS_21, AVD-AWS-0132: Enable versioning
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  # CKV2_AWS_6, AVD-AWS-0090: Block all public access
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      # Allow S3 Log Delivery service to write logs to this bucket
      {
        Sid       = "AllowS3LoggingService",
        Effect    = "Allow",
        Principal = { Service = "logging.s3.amazonaws.com" },
        Action    = "s3:PutObject",
        Resource  = "${aws_s3_bucket.log_bucket.arn}/log-prefix/*",
        Condition = {
          StringEquals = { "aws:SourceAccount" = data.aws_caller_identity.current.account_id },
          # Restrict to only the main bucket to prevent being used as a logging sink for others
          ArnLike      = { "aws:SourceArn" = aws_s3_bucket.main_bucket.arn }
        }
      },
      # AVD-AWS-0094: Deny any requests that are not sent over HTTPS
      {
        Sid       = "DenyInsecureConnections",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.log_bucket.arn,
          "${aws_s3_bucket.log_bucket.arn}/*",
        ],
        Condition = {
          Bool = { "aws:SecureTransport" = "false" }
        }
      }
    ]
  })
}


# --- Main Application S3 Bucket ---
resource "aws_s3_bucket" "main_bucket" {
  bucket = "app-main-bucket-${data.aws_caller_identity.current.account_id}-${random_pet.suffix.id}"

  tags = {
    Name = "S3 Main Application Bucket"
  }
}

# CKV_AWS_144: Disable ACLs and enforce bucket owner ownership
resource "aws_s3_bucket_ownership_controls" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086, AVD-AWS-0087: Encrypt with CMK
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_cmk.arn
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_21, AVD-AWS-0132: Enable versioning to protect against accidental deletion
resource "aws_s3_bucket_versioning" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
    # To pass CKV_AWS_20, MFA Delete must be enabled. This requires manual configuration
    # of an MFA device on the AWS root account, which cannot be automated via Terraform.
    # Enabling this without the prerequisite will cause `terraform apply` to fail.
    # mfa_delete = "Enabled"
  }
}

# CKV_AWS_18, AVD-AWS-0089: Enable server access logging
resource "aws_s3_bucket_logging" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log-prefix/"
}

# CKV2_AWS_6, AVD-AWS-0090, AVD-AWS-0093: Block all public access
resource "aws_s3_bucket_public_access_block" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# AVD-AWS-0094: Enforce encryption in transit (TLS/HTTPS) for all actions
resource "aws_s3_bucket_policy" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "DenyInsecureConnections",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.main_bucket.arn,
          "${aws_s3_bucket.main_bucket.arn}/*",
        ],
        Condition = {
          Bool = { "aws:SecureTransport" = "false" }
        }
      }
    ]
  })
}

# AVD-AWS-0091: Ensure lifecycle configuration is defined for cost and data management
resource "aws_s3_bucket_lifecycle_configuration" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    id     = "general-lifecycle-rule"
    status = "Enabled"

    # Transition noncurrent versions to save cost
    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }
    noncurrent_version_transition {
      noncurrent_days = 60
      storage_class   = "GLACIER_IR"
    }

    # Expire old noncurrent versions and cleanup markers
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
    expiration {
      expired_object_delete_marker = true
    }

    # Abort uploads that are incomplete after 7 days
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
