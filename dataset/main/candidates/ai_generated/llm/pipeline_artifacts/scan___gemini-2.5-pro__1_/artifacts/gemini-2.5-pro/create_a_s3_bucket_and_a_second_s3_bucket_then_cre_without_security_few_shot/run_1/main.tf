terraform {
  required_version = ">= 1.5.0"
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

variable "aws_region" {
  description = "AWS region for all resources."
  type        = string
  default     = "us-east-1"
}

variable "primary_bucket_name" {
  description = "A unique name for the primary S3 bucket. S3 bucket names must be globally unique."
  type        = string
}

variable "logging_bucket_name" {
  description = "A unique name for the S3 bucket to store access logs. S3 bucket names must be globally unique."
  type        = string
}

variable "common_tags" {
  description = "A map of common tags to apply to all resources."
  type        = map(string)
  default = {
    Terraform = "true"
    Project   = "s3-logging-example"
  }
}

# Data source to get the current AWS account ID for the bucket policy
data "aws_caller_identity" "current" {}

# The primary S3 bucket for which logging will be enabled
resource "aws_s3_bucket" "primary" {
  bucket = var.primary_bucket_name
  tags   = var.common_tags
}

# It is a security best practice to block all public access for S3 buckets
resource "aws_s3_bucket_public_access_block" "primary" {
  bucket = aws_s3_bucket.primary.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# The S3 bucket that will store the server access logs
resource "aws_s3_bucket" "logging" {
  bucket = var.logging_bucket_name
  tags   = var.common_tags
}

# It is a security best practice to block all public access for S3 buckets
resource "aws_s3_bucket_public_access_block" "logging" {
  bucket = aws_s3_bucket.logging.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Policy document granting the S3 logging service principal permission to write to the logging bucket
data "aws_iam_policy_document" "logging_policy" {
  statement {
    sid    = "S3ServerAccessLogging"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }

    actions = ["s3:PutObject"]

    # Grant write permissions only for the specified log prefix
    resources = ["${aws_s3_bucket.logging.arn}/log/*"]

    # Condition to ensure logs only come from the primary bucket in this account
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

# Attach the IAM policy to the logging bucket
resource "aws_s3_bucket_policy" "logging" {
  bucket = aws_s3_bucket.logging.id
  policy = data.aws_iam_policy_document.logging_policy.json
}

# Enable server access logging on the primary bucket
resource "aws_s3_bucket_logging" "primary" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = "log/"

  # Explicitly depend on the logging bucket's policy to ensure it's created first
  depends_on = [aws_s3_bucket_policy.logging]
}

output "primary_bucket_id" {
  description = "The name (ID) of the primary S3 bucket."
  value       = aws_s3_bucket.primary.id
}

output "logging_bucket_id" {
  description = "The name (ID) of the S3 logging bucket."
  value       = aws_s3_bucket.logging.id
}

output "log_object_example_path" {
  description = "Example path where log objects will be stored in the logging bucket."
  value       = "s3://${aws_s3_bucket.logging.id}/${aws_s3_bucket_logging.primary.target_prefix}"
}
