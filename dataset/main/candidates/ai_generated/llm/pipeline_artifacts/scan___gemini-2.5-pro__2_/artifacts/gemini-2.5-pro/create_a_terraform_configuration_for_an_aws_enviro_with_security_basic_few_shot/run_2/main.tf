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

# Variable definitions for customizable inputs
variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name for the secure S3 bucket. Must be globally unique."
  type        = string
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

variable "kms_key_description" {
  description = "Description for the KMS CMK."
  type        = string
  default     = "KMS key for S3 bucket server-side encryption"
}

variable "kms_key_deletion_window_days" {
  description = "The number of days to wait before deleting the KMS key."
  type        = number
  default     = 10
}

# Data source to get the current AWS account ID for the KMS policy
data "aws_caller_identity" "current" {}

# --- KMS Key for Encryption ---

resource "aws_kms_key" "s3_key" {
  # Security Control: Defines a customer-managed key for granular control over encryption.
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window_days
  enable_key_rotation     = true # Security Control: Enables automatic annual rotation of the key material.

  # Security Control: Least-privilege IAM policy for the KMS key.
  # This policy allows only the root user of the account to manage the key.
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

  tags = {
    Name = "${var.bucket_name}-s3-key"
  }
}

# --- S3 Bucket and Security Configurations ---

resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name
}

# Security Control: Enforce encryption in transit by rejecting non-HTTPS requests.
resource "aws_s3_bucket_policy" "require_tls" {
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
          "${aws_s3_bucket.secure_bucket.arn}/*",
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
    # Security Control: S3 Bucket Key reduces KMS requests and costs.
    bucket_key_enabled = true
  }
}

# Security Control: Enable access logging for all actions on the S3 bucket.
resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

# Security Control: Enable versioning to protect against accidental deletion or overwrites.
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}
