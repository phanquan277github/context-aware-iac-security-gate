terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

#------------------------------------------------------------------------------
# KMS Customer Managed Key (CMK) for Encryption
# CKV_AWS_33, AVD-AWS-0065: Ensure KMS key rotation is enabled.
# CKV_AWS_49, AVD-AWS-0062: No wildcard principals in KMS key policy.
#------------------------------------------------------------------------------
resource "aws_kms_key" "s3_storage_key" {
  description             = "KMS CMK for secure S3 bucket encryption"
  is_enabled              = true
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags = {
    Name        = "s3-storage-key"
    Environment = "production"
  }

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-key-policy-s3"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
    ]
  })
}

resource "aws_kms_alias" "s3_storage_key" {
  name          = "alias/s3-storage-key"
  target_key_id = aws_kms_key.s3_storage_key.key_id
}

#------------------------------------------------------------------------------
# S3 Bucket for Access Logging
# This bucket stores logs for the main S3 bucket.
# It is configured with the same high security standards.
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "access_logs" {
  bucket_prefix = "secure-access-logs-${data.aws_caller_identity.current.account_id}-"

  tags = {
    Name        = "s3-access-logs-bucket"
    Environment = "production"
  }
}

resource "aws_s3_bucket_ownership_controls" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  rule {
    # CKV_AWS_144, AVD-AWS-0092: Disables ACLs for simplified access control.
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  # CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, CKV2_AWS_6, AVD-AWS-0091
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  # CKV_AWS_21, AVD-AWS-0094: Enable versioning.
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  # CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086, AVD-AWS-0087
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_storage_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  # CKV_AWS_22, CKV2_AWS_8: Defines lifecycle rules.
  rule {
    id     = "log-expiration"
    status = "Enabled"

    expiration {
      days = 90
    }
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

#------------------------------------------------------------------------------
# Secure S3 Bucket
# The primary bucket for application data.
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "secure_storage" {
  bucket_prefix = "secure-app-storage-${data.aws_caller_identity.current.account_id}-"
  tags = {
    Name        = "secure-application-storage-bucket"
    Environment = "production"
  }
}

resource "aws_s3_bucket_versioning" "secure_storage" {
  bucket = aws_s3_bucket.secure_storage.id
  # CKV_AWS_21, AVD-AWS-0094: Enable versioning for data protection.
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "secure_storage" {
  bucket = aws_s3_bucket.secure_storage.id

  # CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086, AVD-AWS-0087, AVD-AWS-0132
  # Enforce server-side encryption with the customer-managed KMS key.
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_storage_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS costs
  }
}

resource "aws_s3_bucket_public_access_block" "secure_storage" {
  bucket = aws_s3_bucket.secure_storage.id

  # CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, CKV2_AWS_6
  # AVD-AWS-0088, AVD-AWS-0091, AVD-AWS-0093
  # Block all forms of public access.
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "secure_storage" {
  bucket = aws_s3_bucket.secure_storage.id

  # CKV_AWS_18, AVD-AWS-0089: Enable server access logging.
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "logs/"
}

resource "aws_s3_bucket_ownership_controls" "secure_storage" {
  bucket = aws_s3_bucket.secure_storage.id
  # CKV_AWS_144, AVD-AWS-0092: Use BucketOwnerEnforced for object ownership.
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
  depends_on = [aws_s3_bucket_public_access_block.secure_storage]
}

resource "aws_s3_bucket_lifecycle_configuration" "secure_storage" {
  bucket = aws_s3_bucket.secure_storage.id
  # CKV_AWS_22, CKV2_AWS_8: Defines lifecycle rules for cost and data management.
  rule {
    id     = "main-lifecycle"
    status = "Enabled"

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 60
      storage_class = "INTELLIGENT_TIERING"
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "GLACIER"
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_s3_bucket_policy" "secure_storage" {
  bucket = aws_s3_bucket.secure_storage.id

  # CKV_AWS_143, AVD-AWS-0090: Enforce encryption in transit.
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "RequireEncryptionInTransit"
    Statement = [
      {
        Sid    = "DenyIncorrectEncryptionHeader"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action = "s3:PutObject"
        Resource = [
          "${aws_s3_bucket.secure_storage.arn}/*",
        ]
        Condition = {
          StringNotEquals = {
            "s3:x-amz-server-side-encryption" = "aws:kms"
          }
        }
      },
      {
        Sid    = "DenyUnencryptedObjectUploads"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action = "s3:PutObject"
        Resource = [
          "${aws_s3_bucket.secure_storage.arn}/*",
        ]
        Condition = {
          Null = {
            "s3:x-amz-server-side-encryption" = "true"
          }
        }
      },
      {
        Sid    = "AllowSSLRequestsOnly"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action = "s3:*"
        Resource = [
          aws_s3_bucket.secure_storage.arn,
          "${aws_s3_bucket.secure_storage.arn}/*",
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
