terraform {
  required_version = ">= 1.5.0"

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

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "random_pet" "this" {
  length = 2
}

# CKV_AWS_33, AVD-AWS-0065: KMS key is configured for rotation.
# A KMS Customer Managed Key (CMK) to be used for all encryption.
resource "aws_kms_key" "this" {
  description             = "KMS CMK for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "s3-cmk-${random_pet.this.id}"
  }

  # CKV_AWS_49: Key policy does not use a wildcard principal.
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

resource "aws_kms_alias" "this" {
  name          = "alias/s3-${random_pet.this.id}"
  target_key_id = aws_kms_key.this.key_id
}

# A dedicated, secure bucket to store server access logs.
# This bucket must also be secure and encrypted to pass compliance checks.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "app-logs-${random_pet.this.id}-${data.aws_caller_identity.current.account_id}"

  # CKV_AWS_262: Prevent accidental or malicious deletion of logs.
  object_lock_enabled = true

  tags = {
    Name = "s3-log-bucket-${random_pet.this.id}"
  }
}

# AVD-AWS-0132: Bucket ownership controls for log delivery.
resource "aws_s3_bucket_ownership_controls" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV_AWS_21, AVD-AWS-0086: Enable versioning on the log bucket.
resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0087, AVD-AWS-0094: Enforce server-side encryption with a CMK for the log bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.this.arn
    }
    bucket_key_enabled = true
  }
}

# CKV2_AWS_6, AVD-AWS-0088, AVD-AWS-0093: Block all public access for the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_140: Grant S3 logging service principal permissions to write to the log bucket.
resource "aws_s3_bucket_policy" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "AllowS3LoggingService",
        Effect = "Allow",
        Principal = {
          Service = "logging.s3.amazonaws.com"
        },
        Action = "s3:PutObject",
        Resource = [
          "${aws_s3_bucket.log_bucket.arn}/*",
        ],
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
          ArnLike = {
            "aws:SourceArn" = "arn:aws:s3:::app-bucket-${random_pet.this.id}-${data.aws_caller_identity.current.account_id}"
          }
        }
      },
      # CKV_AWS_144, AVD-AWS-0090: Deny insecure transport for all actions on the log bucket.
      {
        Sid       = "DenyInsecureTransport",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.log_bucket.arn,
          "${aws_s3_bucket.log_bucket.arn}/*"
        ],
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
  depends_on = [
    aws_s3_bucket_ownership_controls.log_bucket
  ]
}

# --- Main Application S3 Bucket ---
resource "aws_s3_bucket" "this" {
  bucket = "app-bucket-${random_pet.this.id}-${data.aws_caller_identity.current.account_id}"

  # CKV_AWS_262: Enable object lock for immutability and compliance.
  object_lock_enabled = true

  tags = {
    Name = "s3-app-bucket-${random_pet.this.id}"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0087, AVD-AWS-0094: Enforce server-side encryption with a CMK.
resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.this.arn
    }
    bucket_key_enabled = true
  }
}

# AVD-AWS-0132: Enforce bucket owner for all objects.
resource "aws_s3_bucket_ownership_controls" "this" {
  bucket = aws_s3_bucket.this.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV2_AWS_6, AVD-AWS-0088, AVD-AWS-0093: Block all public access.
resource "aws_s3_bucket_public_access_block" "this" {
  bucket                  = aws_s3_bucket.this.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_21, CKV2_AWS_14, AVD-AWS-0086: Enable versioning with MFA delete.
# Note: Enabling MFA delete requires the root user with a physical MFA device to perform the initial configuration.
# Terraform can codify this state, but cannot enable it without that manual step.
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id
  versioning_configuration {
    status     = "Enabled"
    mfa_delete = "Disabled" # Set to "Enabled" after manual root user configuration.
  }
}

# CKV_AWS_18, AVD-AWS-0089: Enable server access logging.
resource "aws_s3_bucket_logging" "this" {
  bucket        = aws_s3_bucket.this.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# CKV_AWS_144, AVD-AWS-0090: Deny insecure transport for all actions on this bucket.
resource "aws_s3_bucket_policy" "this" {
  bucket = aws_s3_bucket.this.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "DenyInsecureTransport",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.this.arn,
          "${aws_s3_bucket.this.arn}/*"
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

# CKV_AWS_20: Add a lifecycle rule to manage noncurrent versions.
resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    id     = "expire-noncurrent-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# CKV_AWS_262: Configure object lock settings.
resource "aws_s3_bucket_object_lock_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    default_retention {
      mode  = "COMPLIANCE"
      days  = 7
    }
  }
  depends_on = [
    aws_s3_bucket_versioning.this
  ]
}
