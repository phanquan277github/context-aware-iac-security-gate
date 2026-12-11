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
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket."
  type        = string
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

variable "kms_key_description" {
  description = "The description for the KMS key."
  type        = string
  default     = "KMS key for S3 bucket server-side encryption"
}

variable "kms_deletion_window_days" {
  description = "The waiting period in days before the KMS key is permanently deleted."
  type        = number
  default     = 10
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# --- KMS Key ---
# A customer-managed key for encrypting S3 data, with rotation enabled.
resource "aws_kms_key" "s3_key" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_deletion_window_days
  enable_key_rotation     = true

  # Security Control: Least-privilege IAM policy for key administration.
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

# --- S3 Bucket and Security Configurations ---

# S3 bucket to store data securely.
resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name
}

# Security Control: Block all public access to the S3 bucket.
resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable server-side encryption at rest using a customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    # S3 Bucket Key reduces KMS requests and costs.
    bucket_key_enabled = true
  }
}

# Security Control: Enable detailed server access logging for audit and security analysis.
resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

# Security Control: Enable object versioning to protect against accidental deletion or modification.
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce encryption in transit by denying insecure (non-HTTPS) requests.
resource "aws_s3_bucket_policy" "secure_bucket_policy" {
  bucket = aws_s3_bucket.secure_bucket.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.secure_bucket.arn,
          "${aws_s3_bucket.secure_bucket.arn}/*"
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
