terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources."
  type        = string
  default     = "us-east-1"
}

variable "log_prefix" {
  description = "The prefix for S3 server access log objects."
  type        = string
  default     = "log/"
}

# Use a random suffix to ensure bucket names are globally unique
resource "random_pet" "suffix" {
  length = 2
}

# Data source to get the current AWS Account ID for the bucket policy
data "aws_caller_identity" "current" {}

# --- Primary S3 Bucket (to be logged) ---

resource "aws_s3_bucket" "primary" {
  bucket = "primary-bucket-for-logging-${random_pet.suffix.id}"

  tags = {
    Name        = "Primary Bucket"
    Description = "This bucket's access will be logged."
  }
}

# Block all public access for the primary bucket
resource "aws_s3_bucket_public_access_block" "primary" {
  bucket = aws_s3_bucket.primary.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce bucket owner ownership, disabling ACLs (recommended)
resource "aws_s3_bucket_ownership_controls" "primary" {
  bucket = aws_s3_bucket.primary.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# --- Logging S3 Bucket (to store logs) ---

resource "aws_s3_bucket" "logging" {
  bucket = "logging-storage-bucket-${random_pet.suffix.id}"

  tags = {
    Name        = "Logging Bucket"
    Description = "This bucket stores server access logs."
  }
}

# Block all public access for the logging bucket
resource "aws_s3_bucket_public_access_block" "logging" {
  bucket = aws_s3_bucket.logging.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce bucket owner ownership for the logging bucket
resource "aws_s3_bucket_ownership_controls" "logging" {
  bucket = aws_s3_bucket.logging.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Bucket policy to allow the S3 logging service to write logs to the logging bucket
data "aws_iam_policy_document" "logging" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }

    actions = [
      "s3:PutObject",
    ]

    resources = [
      "${aws_s3_bucket.logging.arn}/${var.log_prefix}*",
    ]

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.primary.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "logging" {
  bucket = aws_s3_bucket.logging.id
  policy = data.aws_iam_policy_document.logging.json
}

# --- Logging Configuration ---

# Configure server access logging on the primary bucket
resource "aws_s3_bucket_server_access_logging_configuration" "primary" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = var.log_prefix

  # This dependency ensures the logging bucket's policy is in place before logging is enabled
  depends_on = [aws_s3_bucket_policy.logging]
}


# --- Outputs ---

output "primary_bucket_name" {
  description = "The name of the primary S3 bucket."
  value       = aws_s3_bucket.primary.bucket
}

output "primary_bucket_arn" {
  description = "The ARN of the primary S3 bucket."
  value       = aws_s3_bucket.primary.arn
}

output "logging_bucket_name" {
  description = "The name of the S3 bucket used for storing logs."
  value       = aws_s3_bucket.logging.bucket
}

output "logging_bucket_arn" {
  description = "The ARN of the S3 bucket used for storing logs."
  value       = aws_s3_bucket.logging.arn
}
