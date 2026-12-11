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

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# KMS Customer Managed Key (CMK) for encrypting the main S3 bucket
resource "aws_kms_key" "s3_main_key" {
  description             = "KMS CMK for the main secure S3 bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags = {
    Name = "s3-main-secure-bucket-key"
  }

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-s3-main-key-policy",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
    ]
  })
}

resource "aws_kms_alias" "s3_main_key_alias" {
  name          = "alias/s3-main-secure-bucket-key"
  target_key_id = aws_kms_key.s3_main_key.key_id
}

# KMS CMK for encrypting the S3 access logging bucket
resource "aws_kms_key" "s3_log_key" {
  description             = "KMS CMK for the S3 access logs bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags = {
    Name = "s3-access-logs-bucket-key"
  }

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-s3-log-key-policy",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
    ]
  })
}

resource "aws_kms_alias" "s3_log_key_alias" {
  name          = "alias/s3-access-logs-bucket-key"
  target_key_id = aws_kms_key.s3_log_key.key_id
}

# A dedicated, secure bucket to store server access logs
resource "aws_s3_bucket" "s3_access_logs" {
  bucket = "secure-access-logs-bucket-${data.aws_caller_identity.current.account_id}-${random_string.suffix.result}"
  # CKV_AWS_20: S3 buckets should have ACLs disabled
  # AVD-AWS-0196: S3 buckets should have ACLs disabled
  # We are setting ACL to 'private' and disabling public access below.
  # For logging target buckets, the 'log-delivery-write' ACL is a common and secure practice,
  # but this example uses a bucket policy for finer control which is preferred.
}

resource "aws_s3_bucket_acl" "s3_access_logs_acl" {
  bucket = aws_s3_bucket.s3_access_logs.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "s3_access_logs_ownership" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Block all public access for the logging bucket
resource "aws_s3_bucket_public_access_block" "s3_access_logs_pab" {
  bucket = aws_s3_bucket.s3_access_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning for the logging bucket
resource "aws_s3_bucket_versioning" "s3_access_logs_versioning" {
  bucket = aws_s3_bucket.s3_access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Encrypt the logging bucket with its own CMK
resource "aws_s3_bucket_server_side_encryption_configuration" "s3_access_logs_sse" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_log_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Enforce secure transport (TLS) for the logging bucket
resource "aws_s3_bucket_policy" "s3_access_logs_policy" {
  bucket = aws_s3_bucket.s3_access_logs.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowS3LoggingService"
        Effect    = "Allow"
        Principal = { Service = "logging.s3.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.s3_access_logs.arn}/*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
          ArnLike = {
            # This condition prevents other accounts from writing logs to this bucket
            "aws:SourceArn" = "arn:aws:s3:::*"
          }
        }
      },
      {
        Sid    = "EnforceTLS"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action = "s3:*"
        Resource = [
          aws_s3_bucket.s3_access_logs.arn,
          "${aws_s3_bucket.s3_access_logs.arn}/*",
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

# Main S3 bucket configured for maximum security and compliance
resource "aws_s3_bucket" "main_secure_bucket" {
  bucket = "main-secure-production-bucket-${data.aws_caller_identity.current.account_id}-${random_string.suffix.result}"
}

# Disable ACLs in favor of IAM policies and bucket policies
resource "aws_s3_bucket_ownership_controls" "main_secure_bucket_ownership" {
  bucket = aws_s3_bucket.main_secure_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
  depends_on = [aws_s3_bucket_public_access_block.main_secure_bucket_pab]
}

resource "aws_s3_bucket_acl" "main_secure_bucket_acl" {
  bucket = aws_s3_bucket.main_secure_bucket.id
  acl    = "private"
  depends_on = [
    aws_s3_bucket_ownership_controls.main_secure_bucket_ownership
  ]
}

# CKV2_AWS_6, AVD-AWS-0090, AVD-AWS-0093: Ensure public access block is enabled
resource "aws_s3_bucket_public_access_block" "main_secure_bucket_pab" {
  bucket = aws_s3_bucket.main_secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_21, AVD-AWS-0094: Ensure versioning is enabled
resource "aws_s3_bucket_versioning" "main_secure_bucket_versioning" {
  bucket = aws_s3_bucket.main_secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0087, AVD-AWS-0088: Ensure server-side encryption with CMK
resource "aws_s3_bucket_server_side_encryption_configuration" "main_secure_bucket_sse" {
  bucket = aws_s3_bucket.main_secure_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_main_key.arn
      sse_algorithm     = "aws:kms"
    }
    # CKV_AWS_144: S3 bucket should have bucket key enabled
    bucket_key_enabled = true
  }
}

# CKV_AWS_18, AVD-AWS-0089: Ensure server access logging is enabled
resource "aws_s3_bucket_logging" "main_secure_bucket_logging" {
  bucket = aws_s3_bucket.main_secure_bucket.id

  target_bucket = aws_s3_bucket.s3_access_logs.id
  target_prefix = "log/"
}

# AVD-AWS-0132: Bucket policy should enforce secure transport (TLS)
resource "aws_s3_bucket_policy" "main_secure_bucket_policy" {
  bucket = aws_s3_bucket.main_secure_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EnforceTLS"
        Effect = "Deny"
        Principal = {
          "AWS" : "*"
        }
        Action = "s3:*"
        Resource = [
          aws_s3_bucket.main_secure_bucket.arn,
          "${aws_s3_bucket.main_secure_bucket.arn}/*",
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

# AVD-AWS-0086: Ensure a lifecycle policy is configured
resource "aws_s3_bucket_lifecycle_configuration" "main_secure_bucket_lifecycle" {
  bucket = aws_s3_bucket.main_secure_bucket.id

  rule {
    id = "log"

    filter {
      prefix = "log/"
    }

    status = "Enabled"

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 60
      storage_class = "GLACIER"
    }

    expiration {
      days = 400
    }
  }

  rule {
    id     = "general"
    status = "Enabled"

    filter {
      prefix = "/"
    }

    # Clean up incomplete multipart uploads after 7 days
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }

    # Expire non-current versions after 90 days
    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    # Transition non-current versions to a cheaper storage class
    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }
  }
}
