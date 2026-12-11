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
  description = "The AWS region to create resources in."
  type        = string
  default     = "us-east-1"
}

variable "primary_bucket_name" {
  description = "The unique name for the primary S3 bucket."
  type        = string
}

variable "logging_bucket_name" {
  description = "The unique name for the S3 bucket that will store logs."
  type        = string
}

variable "log_prefix" {
  description = "The prefix for the log object keys."
  type        = string
  default     = "log/"
}

# The primary S3 bucket that will be logged
resource "aws_s3_bucket" "primary" {
  bucket = var.primary_bucket_name
}

resource "aws_s3_bucket_public_access_block" "primary" {
  bucket = aws_s3_bucket.primary.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# The S3 bucket where logs will be stored
resource "aws_s3_bucket" "logging" {
  bucket = var.logging_bucket_name
}

resource "aws_s3_bucket_public_access_block" "logging" {
  bucket = aws_s3_bucket.logging.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Recommended S3 bucket ownership settings for new buckets
resource "aws_s3_bucket_ownership_controls" "logging" {
  bucket = aws_s3_bucket.logging.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# IAM policy document to allow the S3 logging service to write to the logging bucket
data "aws_iam_policy_document" "logging_policy_doc" {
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
  }
}

# Attach the policy to the logging bucket
resource "aws_s3_bucket_policy" "logging" {
  bucket = aws_s3_bucket.logging.id
  policy = data.aws_iam_policy_document.logging_policy_doc.json

  # The policy depends on the ownership controls being in place
  depends_on = [aws_s3_bucket_ownership_controls.logging]
}

# Enable logging on the primary bucket
resource "aws_s3_bucket_logging" "primary" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = var.log_prefix
}

output "primary_bucket_id" {
  description = "The ID (name) of the primary S3 bucket."
  value       = aws_s3_bucket.primary.id
}

output "primary_bucket_arn" {
  description = "The ARN of the primary S3 bucket."
  value       = aws_s3_bucket.primary.arn
}

output "logging_bucket_id" {
  description = "The ID (name) of the logging S3 bucket."
  value       = aws_s3_bucket.logging.id
}

output "logging_bucket_arn" {
  description = "The ARN of the logging S3 bucket."
  value       = aws_s3_bucket.logging.arn
}
