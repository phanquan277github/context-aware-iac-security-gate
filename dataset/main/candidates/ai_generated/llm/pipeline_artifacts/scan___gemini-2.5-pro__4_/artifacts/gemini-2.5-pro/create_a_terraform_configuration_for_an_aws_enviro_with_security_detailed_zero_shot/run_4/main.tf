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
data "aws_canonical_user_id" "current" {}

resource "aws_kms_key" "s3_storage_key" {
  description             = "KMS CMK for secure S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name        = "s3-storage-cmk"
    ManagedBy   = "Terraform"
    Environment = "Production"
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

resource "aws_s3_bucket" "log_storage" {
  bucket = "my-secure-app-access-logs-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name        = "s3-access-logs"
    ManagedBy   = "Terraform"
    Environment = "Production"
  }
}

resource "aws_s3_bucket_acl" "log_storage_acl" {
  bucket = aws_s3_bucket.log_storage.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_versioning" "log_storage_versioning" {
  bucket = aws_s3_bucket.log_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_storage_encryption" {
  bucket = aws_s3_bucket.log_storage.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_storage_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "log_storage_public_access" {
  bucket                  = aws_s3_bucket.log_storage.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "log_storage_policy" {
  bucket = aws_s3_bucket.log_storage.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "RequireTLS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.log_storage.arn,
          "${aws_s3_bucket.log_storage.arn}/*",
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

resource "aws_s3_bucket" "secure_bucket" {
  bucket = "my-super-secure-production-bucket-${data.aws_caller_identity.current.account_id}"
  # CKV_AWS_144, AVD-AWS-0092: Ensure S3 bucket has object lock enabled
  object_lock_enabled = true

  tags = {
    Name        = "secure-production-bucket"
    ManagedBy   = "Terraform"
    Environment = "Production"
  }
}

resource "aws_s3_bucket_acl" "secure_bucket_acl" {
  bucket = aws_s3_bucket.secure_bucket.id
  # CKV_AWS_57, AVD-AWS-0086: S3 buckets should be private
  acl = "private"
}

resource "aws_s3_bucket_versioning" "secure_bucket_versioning" {
  bucket = aws_s3_bucket.secure_bucket.id
  # CKV_AWS_20, AVD-AWS-0091: Ensure S3 bucket versioning is enabled
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "secure_bucket_logging" {
  bucket = aws_s3_bucket.secure_bucket.id
  # CKV_AWS_18, AVD-AWS-0089: S3 access logging should be enabled
  target_bucket = aws_s3_bucket.log_storage.id
  target_prefix = "log/"

  # Needed for Log Delivery group to have access
  # This is managed by the log_storage_acl resource
  depends_on = [aws_s3_bucket_acl.log_storage_acl]
}

resource "aws_s3_bucket_public_access_block" "secure_bucket_public_access" {
  bucket = aws_s3_bucket.secure_bucket.id
  # CKV_AWS_53-56, CKV2_AWS_6, AVD-AWS-0093: Block all public access
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "secure_bucket_policy" {
  bucket = aws_s3_bucket.secure_bucket.id
  # CKV_AWS_145, AVD-AWS-0087: S3 bucket policy should enforce TLS
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "RequireTLS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.secure_bucket.arn,
          "${aws_s3_bucket.secure_bucket.arn}/*",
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

resource "aws_s3_bucket_lifecycle_configuration" "secure_bucket_lifecycle" {
  bucket = aws_s3_bucket.secure_bucket.id
  # CKV_AWS_21: Ensure S3 buckets have a lifecycle policy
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
      storage_class = "GLACIER"
    }

    expiration {
      days = 90
    }
  }

  rule {
    id     = "NoncurrentVersionExpiration"
    status = "Enabled"
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket_encryption" {
  bucket = aws_s3_bucket.secure_bucket.id

  # CKV_AWS_19, CKV2_AWS_6, AVD-AWS-0088: Use customer-managed KMS key for encryption
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_storage_key.arn
    }
    # CKV_AWS_239: Enable S3 bucket key for SSE-KMS
    bucket_key_enabled = true
  }
}
