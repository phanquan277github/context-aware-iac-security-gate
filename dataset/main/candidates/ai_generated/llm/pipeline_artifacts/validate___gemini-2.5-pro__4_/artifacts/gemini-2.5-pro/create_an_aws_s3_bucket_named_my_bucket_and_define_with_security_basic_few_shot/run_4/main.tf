terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region
}

# Get current AWS account and region for policy construction
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# --- Variables for customizable inputs ---

variable "region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket to create."
  type        = string
  default     = "my-secure-app-bucket"
}

variable "logging_bucket_name" {
  description = "The name of the S3 bucket for access logs."
  type        = string
  default     = "my-secure-app-bucket-logs"
}

variable "denied_ip_address" {
  description = "The specific IP address (CIDR notation) to deny access from."
  type        = string
  default     = "8.8.8.8/32" # Example IP
}

# --- KMS Key for S3 Bucket Encryption ---

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

# --- S3 Bucket for Storing Access Logs ---

resource "aws_s3_bucket" "logging_bucket" {
  # Naming convention to avoid conflicts
  bucket = "${var.logging_bucket_name}-${data.aws_caller_identity.current.account_id}"
}

# Security Control: Block all public access for the logging bucket
resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable server-side encryption for the logging bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security Control: Enable versioning for the logging bucket
resource "aws_s3_bucket_versioning" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Apply ACL required for the S3 Log Delivery group
resource "aws_s3_bucket_acl" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  acl    = "log-delivery-write"
}

# --- Main S3 Bucket ---

resource "aws_s3_bucket" "my_bucket" {
  # Naming convention to avoid conflicts
  bucket = "${var.bucket_name}-${data.aws_caller_identity.current.account_id}"
}

# Security Control: Block all public access
resource "aws_s3_bucket_public_access_block" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable server-side encryption at rest using KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable access logging
resource "aws_s3_bucket_logging" "my_bucket" {
  bucket        = aws_s3_bucket.my_bucket.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

# Security Control: Enable object versioning for data protection
resource "aws_s3_bucket_versioning" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Bucket policy to deny access from a specific IP and enforce encryption in transit
resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id

  # Use jsonencode to construct the policy document
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenySpecificIpAndRequireTls"
    Statement = [
      {
        Sid       = "DenyAccessFromSpecificIP"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*"
        ]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.denied_ip_address
          }
        }
      },
      {
        Sid       = "EnforceTls"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*"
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
