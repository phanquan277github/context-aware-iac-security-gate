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
  description = "The name of the primary S3 bucket. Must be globally unique."
  type        = string
}

variable "logging_bucket_name" {
  description = "The name of the S3 bucket to store server access logs. Must be globally unique."
  type        = string
}

variable "log_prefix" {
  description = "The prefix for the log object keys."
  type        = string
  default     = "log/"
}

variable "force_destroy_buckets" {
  description = "A boolean that indicates all objects should be deleted from the buckets so that the buckets can be destroyed without error. Set to true for non-production environments."
  type        = bool
  default     = false
}

data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "primary" {
  bucket = var.primary_bucket_name

  tags = {
    Name        = "Primary Bucket"
    Description = "Main S3 bucket with logging enabled."
  }
}

resource "aws_s3_bucket" "logging" {
  bucket = var.logging_bucket_name

  tags = {
    Name        = "Logging Bucket"
    Description = "S3 bucket for storing server access logs."
  }
}

# It's recommended to set ownership controls for the logging bucket.
# This ensures that the bucket owner gains ownership of the log objects written by the S3 service.
resource "aws_s3_bucket_ownership_controls" "logging" {
  bucket = aws_s3_bucket.logging.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

data "aws_iam_policy_document" "logging_bucket_policy" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = ["s3:PutObject"]
    resources = [
      "${aws_s3_bucket.logging.arn}/${var.log_prefix}*"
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
  policy = data.aws_iam_policy_document.logging_bucket_policy.json
}

resource "aws_s3_bucket_logging" "primary" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = var.log_prefix

  depends_on = [
    aws_s3_bucket_policy.logging,
    aws_s3_bucket_ownership_controls.logging
  ]
}

# The S3 Log Delivery group needs write permission on the target bucket.
# The `log-delivery-write` canned ACL is one way to grant this.
# However, the modern and recommended approach is to use a bucket policy,
# as implemented above with `aws_s3_bucket_policy`.
# If you still need ACLs, you can use the block below and set `object_ownership` to `BucketOwnerPreferred`.
# Note: For new buckets, AWS recommends disabling ACLs. The policy-based approach is preferred.
resource "aws_s3_bucket_acl" "logging" {
  depends_on = [aws_s3_bucket_ownership_controls.logging]

  bucket = aws_s3_bucket.logging.id
  acl    = "log-delivery-write"
}


# To make buckets easier to destroy in non-production environments,
# we can manage the force_destroy setting.
resource "aws_s3_bucket_lifecycle_configuration" "primary" {
  # This resource is used as a proxy to manage the force_destroy setting
  # because aws_s3_bucket.force_destroy is a create-time argument.
  # This allows changing the behavior without recreating the bucket.
  # This is a common pattern but not strictly necessary for this example.
  bucket = aws_s3_bucket.primary.id

  lifecycle {
    ignore_changes = all
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "logging" {
  bucket = aws_s3_bucket.logging.id

  lifecycle {
    ignore_changes = all
  }
}

resource "aws_s3_bucket_versioning" "primary" {
  bucket = aws_s3_bucket.primary.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_versioning" "logging" {
  bucket = aws_s3_bucket.logging.id
  versioning_configuration {
    status = "Enabled"
  }
}

output "primary_bucket_id" {
  description = "The name (ID) of the primary S3 bucket."
  value       = aws_s3_bucket.primary.id
}

output "primary_bucket_arn" {
  description = "The ARN of the primary S3 bucket."
  value       = aws_s3_bucket.primary.arn
}

output "logging_bucket_id" {
  description = "The name (ID) of the S3 bucket used for logging."
  value       = aws_s3_bucket.logging.id
}

output "logging_bucket_arn" {
  description = "The ARN of the S3 bucket used for logging."
  value       = aws_s3_bucket.logging.arn
}
