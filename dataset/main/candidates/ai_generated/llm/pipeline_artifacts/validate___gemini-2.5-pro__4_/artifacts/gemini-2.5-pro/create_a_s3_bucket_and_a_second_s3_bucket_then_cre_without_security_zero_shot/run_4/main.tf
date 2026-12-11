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
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name_prefix" {
  description = "Prefix for the main S3 bucket name. A random suffix will be appended."
  type        = string
  default     = "my-app-bucket"
}

variable "logging_bucket_name_prefix" {
  description = "Prefix for the S3 logging bucket name. A random suffix will be appended."
  type        = string
  default     = "my-app-logs"
}

variable "log_prefix" {
  description = "The prefix for the log object keys in the logging bucket."
  type        = string
  default     = "log/"
}

variable "tags" {
  description = "A map of tags to assign to the resources."
  type        = map(string)
  default = {
    "Terraform"   = "true"
    "Environment" = "example"
  }
}

resource "random_pet" "suffix" {
  length = 2
}

locals {
  bucket_name         = "${var.bucket_name_prefix}-${random_pet.suffix.id}"
  logging_bucket_name = "${var.logging_bucket_name_prefix}-${random_pet.suffix.id}"
}

# -----------------------------------------------------------------------------
# Main S3 Bucket
# -----------------------------------------------------------------------------

resource "aws_s3_bucket" "main" {
  bucket = local.bucket_name
  tags   = var.tags
}

resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# -----------------------------------------------------------------------------
# S3 Bucket for Storing Logs
# -----------------------------------------------------------------------------

resource "aws_s3_bucket" "logging" {
  bucket = local.logging_bucket_name
  tags   = var.tags
}

resource "aws_s3_bucket_versioning" "logging" {
  bucket = aws_s3_bucket.logging.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging" {
  bucket = aws_s3_bucket.logging.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "logging" {
  bucket = aws_s3_bucket.logging.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "logging" {
  bucket = aws_s3_bucket.logging.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

data "aws_iam_policy_document" "s3_logging_policy" {
  statement {
    sid    = "S3ServerAccessLogsPolicy"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = [
      "s3:PutObject"
    ]
    resources = [
      "${aws_s3_bucket.logging.arn}/${var.log_prefix}*"
    ]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values = [
        aws_s3_bucket.main.arn
      ]
    }
  }
}

resource "aws_s3_bucket_policy" "logging" {
  bucket = aws_s3_bucket.logging.id
  policy = data.aws_iam_policy_document.s3_logging_policy.json

  depends_on = [
    aws_s3_bucket_ownership_controls.logging
  ]
}

# -----------------------------------------------------------------------------
# S3 Bucket Logging Configuration
# -----------------------------------------------------------------------------

resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = var.log_prefix

  depends_on = [
    aws_s3_bucket_policy.logging
  ]
}

# -----------------------------------------------------------------------------
# Outputs
# -----------------------------------------------------------------------------

output "main_bucket_id" {
  description = "The name/ID of the main S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "main_bucket_arn" {
  description = "The ARN of the main S3 bucket."
  value       = aws_s3_bucket.main.arn
}

output "logging_bucket_id" {
  description = "The name/ID of the S3 bucket used for storing access logs."
  value       = aws_s3_bucket.logging.id
}

output "logging_bucket_arn" {
  description = "The ARN of the S3 bucket used for storing access logs."
  value       = aws_s3_bucket.logging.arn
}
