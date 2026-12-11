terraform {
  required_version = ">= 1.5.0"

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
  region = var.aws_region
}

variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The base name for the primary S3 bucket. A random suffix will be appended."
  type        = string
  default     = "my-app-bucket"
}

variable "logging_bucket_name" {
  description = "The base name for the S3 bucket to store server access logs. A random suffix will be appended."
  type        = string
  default     = "my-app-logs"
}

variable "log_prefix" {
  description = "The prefix for the log object keys."
  type        = string
  default     = "log/"
}

variable "tags" {
  description = "A map of tags to apply to the resources."
  type        = map(string)
  default = {
    Terraform = "true"
    Project   = "S3-Logging-Example"
  }
}

data "aws_caller_identity" "current" {}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

locals {
  bucket_names = {
    main    = "${var.bucket_name}-${random_string.suffix.result}"
    logging = "${var.logging_bucket_name}-${random_string.suffix.result}"
  }
}

resource "aws_s3_bucket" "main" {
  bucket = local.bucket_names.main
  tags   = var.tags
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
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

resource "aws_s3_bucket" "logging" {
  bucket = local.bucket_names.logging
  tags   = var.tags
}

resource "aws_s3_bucket_public_access_block" "logging" {
  bucket = aws_s3_bucket.logging.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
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

resource "aws_s3_bucket_ownership_controls" "logging" {
  bucket = aws_s3_bucket.logging.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

data "aws_iam_policy_document" "logging" {
  statement {
    sid    = "S3ServerAccessLogsPolicy"
    effect = "Allow"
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
      values   = [aws_s3_bucket.main.arn]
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

  depends_on = [
    aws_s3_bucket_ownership_controls.logging,
  ]
}

resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = var.log_prefix

  depends_on = [
    aws_s3_bucket_policy.logging,
  ]
}

output "main_s3_bucket_id" {
  description = "The name (ID) of the primary S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "main_s3_bucket_arn" {
  description = "The ARN of the primary S3 bucket."
  value       = aws_s3_bucket.main.arn
}

output "logging_s3_bucket_id" {
  description = "The name (ID) of the S3 bucket used for storing logs."
  value       = aws_s3_bucket.logging.id
}

output "logging_s3_bucket_arn" {
  description = "The ARN of the S3 bucket used for storing logs."
  value       = aws_s3_bucket.logging.arn
}
