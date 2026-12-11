terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

locals {
  # Common tags for resource identification and cost allocation
  common_tags = {
    Terraform   = "true"
    Environment = "production"
    Project     = "secure-s3-storage"
  }
}

# --- KMS Customer-Managed Key ---
# A customer-managed KMS key provides granular control over encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 7 # The minimum allowed deletion window (7-30 days).
  enable_key_rotation     = true

  # Security Control: Least-privilege key policy.
  # This default policy grants the AWS account root user full control over the key.
  # Additional IAM users/roles must be explicitly added to this policy to use the key.
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "key-default-1"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      }
    ]
  })

  tags = local.common_tags
}

data "aws_caller_identity" "current" {}

# --- S3 Bucket and Security Configurations ---
# The bucket name must be globally unique.
resource "aws_s3_bucket" "secure_bucket" {
  bucket = "my-secure-bucket-1a2b3c4d5e6f" # CHANGE THIS to a globally unique name

  tags = local.common_tags
}

# Security Control: Enforce server-side encryption using our customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket_sse" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Enable S3 Bucket Key for reduced KMS API costs.
  }
}

# Security Control: Enable bucket versioning for data protection and recovery.
resource "aws_s3_bucket_versioning" "secure_bucket_versioning" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Block all public access to the S3 bucket.
# This is a critical security measure to prevent accidental data exposure.
resource "aws_s3_bucket_public_access_block" "secure_bucket_pab" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce encryption in transit by rejecting non-HTTPS requests.
resource "aws_s3_bucket_policy" "secure_bucket_policy" {
  bucket = aws_s3_bucket.secure_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = [
          aws_s3_bucket.secure_bucket.arn,
          "${aws_s3_bucket.secure_bucket.arn}/*",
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

# Note on Logging: For production environments, enable S3 server access logging.
# This requires a separate S3 bucket to store the logs.
# resource "aws_s3_bucket_logging" "secure_bucket_logging" {
#   bucket = aws_s3_bucket.secure_bucket.id
#   target_bucket = aws_s3_bucket.log_bucket.id # Reference a dedicated log bucket
#   target_prefix = "log/"
# }
