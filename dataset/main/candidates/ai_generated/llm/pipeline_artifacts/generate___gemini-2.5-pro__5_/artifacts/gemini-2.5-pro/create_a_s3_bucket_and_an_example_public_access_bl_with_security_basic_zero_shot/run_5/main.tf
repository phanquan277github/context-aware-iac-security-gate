terraform {
  required_version = ">= 1.3"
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

# A customer-managed KMS key for S3 bucket encryption.
# This provides granular control over the encryption keys used for S3 data.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the primary S3 bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name      = "s3-primary-bucket-key"
    ManagedBy = "Terraform"
  }
}

# S3 Bucket for storing server access logs.
# A separate bucket prevents recursive logging and allows for different lifecycle policies.
resource "aws_s3_bucket" "s3_access_logs" {
  bucket_prefix = "myapp-secure-s3-access-logs-"

  # Enable versioning to protect log files from accidental deletion or overwrites.
  versioning {
    enabled = true
  }

  # Enforce server-side encryption for logs using AWS-managed keys.
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  # Manage log file lifecycle to reduce storage costs.
  lifecycle_rule {
    id     = "log-lifecycle"
    enabled = true

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    expiration {
      days = 365
    }
  }

  tags = {
    Name      = "s3-access-logs-bucket"
    ManagedBy = "Terraform"
  }
}

# Block all public access for the logs bucket as a security best practice.
resource "aws_s3_bucket_public_access_block" "s3_access_logs_pab" {
  bucket = aws_s3_bucket.s3_access_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# A resource-based policy to allow the S3 logging service to write logs to this bucket.
resource "aws_s3_bucket_policy" "s3_access_logs_policy" {
  bucket = aws_s3_bucket.s3_access_logs.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "S3ServerAccessLogsPolicy",
        Effect    = "Allow",
        Principal = { Service = "logging.s3.amazonaws.com" },
        Action    = "s3:PutObject",
        Resource  = "${aws_s3_bucket.s3_access_logs.arn}/*",
        Condition = {
          StringEquals = {
            # Restrict writes to logs originating from this AWS account.
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          },
          ArnLike = {
            # Restrict writes to logs originating from the primary S3 bucket.
            "aws:SourceArn" = aws_s3_bucket.primary_s3_bucket.arn
          }
        }
      }
    ]
  })
}


# Secure primary S3 bucket for application data.
resource "aws_s3_bucket" "primary_s3_bucket" {
  bucket_prefix = "myapp-secure-primary-data-"

  # Enable versioning to protect against accidental object deletion or overwrites.
  versioning {
    enabled = true
  }

  # Configure server-side encryption at rest using the customer-managed KMS key.
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.s3_key.arn
        sse_algorithm     = "aws:kms"
      }
      bucket_key_enabled = true
    }
  }

  # Enable S3 server access logging for auditing and security monitoring.
  logging {
    target_bucket = aws_s3_bucket.s3_access_logs.id
    target_prefix = "logs/"
  }

  tags = {
    Name      = "s3-primary-data-bucket"
    ManagedBy = "Terraform"
  }
}

# S3 Public Access Block for the primary bucket.
# This is a critical security control to prevent any form of public access.
resource "aws_s3_bucket_public_access_block" "primary_pab" {
  bucket = aws_s3_bucket.primary_s3_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Bucket policy to enforce encryption in transit by denying non-TLS requests.
resource "aws_s3_bucket_policy" "primary_tls_policy" {
  bucket = aws_s3_bucket.primary_s3_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "Enforce-TLS",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.primary_s3_bucket.arn,
          "${aws_s3_bucket.primary_s3_bucket.arn}/*"
        ],
        Condition = {
          Bool = { "aws:SecureTransport" = "false" }
        }
      }
    ]
  })
}
