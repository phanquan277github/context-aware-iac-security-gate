terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "The AWS region where resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "data_bucket_name" {
  description = "A unique name for the S3 data bucket."
  type        = string
}

variable "logging_bucket_name" {
  description = "A unique name for the S3 access logging bucket."
  type        = string
}

variable "kms_key_deletion_window_in_days" {
  description = "The number of days to wait before deleting the KMS key."
  type        = number
  default     = 10
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

# --- KMS Key for S3 Bucket Encryption ---

resource "aws_kms_key" "s3_bucket_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = var.kms_key_deletion_window_in_days
  enable_key_rotation     = true # Security Control: Enable automatic annual key rotation.

  # Security Control: Least-privilege key policy. Grants account root full access.
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      }
    ]
  })
}

resource "aws_kms_alias" "s3_bucket_key_alias" {
  name          = "alias/${var.data_bucket_name}-key"
  target_key_id = aws_kms_key.s3_bucket_key.key_id
}


# --- S3 Bucket for Access Logs ---

resource "aws_s3_bucket" "logging_bucket" {
  bucket = var.logging_bucket_name
}

# Security Control: Block all public access for the logging bucket.
resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable server-side encryption for the logging bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security Control: Enable versioning for the logging bucket to protect log data.
resource "aws_s3_bucket_versioning" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}


# --- Main Secure S3 Data Bucket ---

resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.data_bucket_name
}

# Security Control: Block all public access by default.
resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce encryption at rest using a customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
    }
    # Enable S3 Bucket Key for performance and cost reduction on KMS API calls.
    bucket_key_enabled = true
  }
}

# Security Control: Enable server access logging for audit and security analysis.
resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket        = aws_s3_bucket.secure_bucket.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "s3-access-logs/${var.data_bucket_name}/"
}

# Security Control: Enable versioning to protect against accidental deletion and overwrites.
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}
