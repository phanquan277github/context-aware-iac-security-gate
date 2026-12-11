terraform {
  required_version = ">= 1.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# Get current AWS account ID for KMS key policy
data "aws_caller_identity" "current" {}

# KMS key for S3 bucket encryption with secure key policy
resource "aws_kms_key" "s3_encryption_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true # Security: Enable automatic key rotation

  # Security: Least-privilege key policy
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "s3-encryption-key-policy"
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
      {
        Sid    = "Allow S3 Service"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = {
    Name        = "s3-encryption-kms-key"
    Purpose     = "S3 bucket encryption"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# KMS key alias for easier identification
resource "aws_kms_alias" "s3_encryption_key_alias" {
  name          = "alias/s3-encryption-key"
  target_key_id = aws_kms_key.s3_encryption_key.key_id
}

# S3 bucket with secure configuration
resource "aws_s3_bucket" "encrypted_bucket" {
  bucket = "my-secure-encrypted-bucket-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name        = "encrypted-s3-bucket"
    Environment = "production"
    ManagedBy   = "terraform"
    Encryption  = "KMS"
  }
}

# Security: Enable versioning for data protection and recovery
resource "aws_s3_bucket_versioning" "encrypted_bucket_versioning" {
  bucket = aws_s3_bucket.encrypted_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Server-side encryption using KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "encrypted_bucket_sse" {
  bucket = aws_s3_bucket.encrypted_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_encryption_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS request costs
  }
}

# Security: Block all public access to the bucket
resource "aws_s3_bucket_public_access_block" "encrypted_bucket_public_access_block" {
  bucket = aws_s3_bucket.encrypted_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Enforce SSL/TLS for all bucket operations
resource "aws_s3_bucket_policy" "encrypted_bucket_ssl_policy" {
  bucket = aws_s3_bucket.encrypted_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "RequireSSLPolicy"
    Statement = [
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.encrypted_bucket.arn,
          "${aws_s3_bucket.encrypted_bucket.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
      {
        Sid       = "DenyIncorrectEncryptionHeader"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.encrypted_bucket.arn}/*"
        Condition = {
          StringNotEquals = {
            "s3:x-amz-server-side-encryption" = "aws:kms"
          }
        }
      }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.encrypted_bucket_public_access_block]
}

# Security: Enable access logging for audit trail
resource "aws_s3_bucket" "access_logs_bucket" {
  bucket = "my-secure-encrypted-bucket-logs-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name        = "s3-access-logs-bucket"
    Environment = "production"
    ManagedBy   = "terraform"
    Purpose     = "S3 access logging"
  }
}

resource "aws_s3_bucket_versioning" "access_logs_bucket_versioning" {
  bucket = aws_s3_bucket.access_logs_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs_bucket_sse" {
  bucket = aws_s3_bucket.access_logs_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # Using AES256 for logs bucket to avoid circular dependency
    }
  }
}

resource "aws_s3_bucket_public_access_block" "access_logs_bucket_public_access_block" {
  bucket = aws_s3_bucket.access_logs_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "encrypted_bucket_logging" {
  bucket = aws_s3_bucket.encrypted_bucket.id

  target_bucket = aws_s3_bucket.access_logs_bucket.id
  target_prefix = "access-logs/"
}

# Security: Lifecycle rule for logs bucket to manage retention
resource "aws_s3_bucket_lifecycle_configuration" "access_logs_lifecycle" {
  bucket = aws_s3_bucket.access_logs_bucket.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 180
      storage_class = "GLACIER"
    }

    expiration {
      days = 365
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# Outputs
output "kms_key_arn" {
  description = "ARN of the KMS key used for S3 encryption"
  value       = aws_kms_key.s3_encryption_key.arn
}

output "kms_key_id" {
  description = "ID of the KMS key used for S3 encryption"
  value       = aws_kms_key.s3_encryption_key.key_id
}

output "s3_bucket_name" {
  description = "Name of the encrypted S3 bucket"
  value       = aws_s3_bucket.encrypted_bucket.id
}

output "s3_bucket_arn" {
  description = "ARN of the encrypted S3 bucket"
  value       = aws_s3_bucket.encrypted_bucket.arn
}
