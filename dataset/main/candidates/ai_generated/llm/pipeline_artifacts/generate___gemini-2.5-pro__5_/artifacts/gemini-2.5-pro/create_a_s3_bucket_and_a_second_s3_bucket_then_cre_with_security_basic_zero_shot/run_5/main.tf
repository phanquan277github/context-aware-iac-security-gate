terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.1"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

# Use a random suffix to ensure S3 bucket names are globally unique
resource "random_id" "suffix" {
  byte_length = 8
}

locals {
  # Centralized tagging for all resources
  tags = {
    Terraform   = "true"
    Environment = "example"
  }
}

# Security Control: Create a customer-managed KMS key for S3 encryption
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags                    = local.tags
}

################################################################################
# Primary S3 Bucket
################################################################################

resource "aws_s3_bucket" "primary_bucket" {
  # Bucket names must be globally unique
  bucket = "primary-bucket-${random_id.suffix.hex}"

  tags = local.tags
}

# Security Control: Block all public access to the primary bucket
resource "aws_s3_bucket_public_access_block" "primary_bucket_public_access" {
  bucket = aws_s3_bucket.primary_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning for data protection and recovery
resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  bucket = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce encryption at rest using a customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_encryption" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true # Enable S3 Bucket Key for reduced KMS costs
  }
}

# Security Control: Enforce encryption in transit by denying non-HTTPS requests
resource "aws_s3_bucket_policy" "primary_bucket_policy" {
  bucket = aws_s3_bucket.primary_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "EnforceTLSTrafficOnly",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.primary_bucket.arn,
          "${aws_s3_bucket.primary_bucket.arn}/*"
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

################################################################################
# S3 Bucket for Storing Access Logs
################################################################################

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "logging-bucket-${random_id.suffix.hex}"

  tags = local.tags
}

# Security Control: Block all public access to the logging bucket
resource "aws_s3_bucket_public_access_block" "logging_bucket_public_access" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning for log file integrity
resource "aws_s3_bucket_versioning" "logging_bucket_versioning" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce encryption at rest for logs
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket_encryption" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Set object ownership to simplify permissions for log delivery
resource "aws_s3_bucket_ownership_controls" "logging_bucket_ownership" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Security Control: Define a lifecycle policy for log retention
resource "aws_s3_bucket_lifecycle_configuration" "logging_bucket_lifecycle" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    id     = "log-expiration"
    status = "Enabled"

    expiration {
      days = 365 # Expire logs after one year
    }
  }
}

# Security Control: Apply a least-privilege policy for the logging bucket
resource "aws_s3_bucket_policy" "logging_bucket_policy" {
  bucket = aws_s3_bucket.logging_bucket.id
  # This policy depends on object ownership being set to BucketOwnerEnforced
  depends_on = [aws_s3_bucket_ownership_controls.logging_bucket_ownership]

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      # Grant S3 Log Delivery service principal permissions to write logs
      {
        Sid       = "S3ServerAccessLogsPolicy",
        Effect    = "Allow",
        Principal = { Service = "logging.s3.amazonaws.com" },
        Action    = "s3:PutObject",
        Resource  = "${aws_s3_bucket.logging_bucket.arn}/log/*",
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.primary_bucket.arn
          },
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      # Enforce encryption in transit for all access to the logging bucket
      {
        Sid       = "EnforceTLSTrafficOnly",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.logging_bucket.arn,
          "${aws_s3_bucket.logging_bucket.arn}/*"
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

data "aws_caller_identity" "current" {}

################################################################################
# Logging Configuration
################################################################################

# Security Control: Enable S3 server access logging for the primary bucket
resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/" # Store logs under the "log/" prefix as requested
}
