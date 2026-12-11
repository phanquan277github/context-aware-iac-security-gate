variable "bucket_name" {
  description = "The name of the S3 bucket."
  type        = string
  default     = "my-secure-bucket-example"
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

variable "kms_key_arn" {
  description = "The ARN of the KMS key for S3 bucket encryption."
  type        = string
}

variable "denied_ip_address" {
  description = "The IP address to deny access from. Must be in CIDR notation (e.g., 203.0.113.1/32)."
  type        = string
  default     = "203.0.113.1/32"
}

variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Creates the S3 bucket with a unique name based on the variable.
resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name
}

# Security Control: Blocks all public access to the S3 bucket.
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforces server-side encryption at rest using AWS KMS.
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enables server access logging for the S3 bucket.
resource "aws_s3_bucket_logging" "main" {
  bucket        = aws_s3_bucket.main.id
  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

# Security Control & Data Integrity: Enables object versioning.
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Attaches a least-privilege bucket policy.
# This policy explicitly denies access from a specific source IP address.
resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "DenyAccessFromSpecificIP",
    Statement = [
      {
        Sid       = "IPAllow",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*",
        ],
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.denied_ip_address
          }
        }
      }
    ]
  })
}
