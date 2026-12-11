terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "main_bucket_prefix" {
  description = "Prefix for the main S3 bucket name"
  type        = string
  default     = "my-app-data"
}

variable "log_bucket_prefix" {
  description = "Prefix for the S3 log bucket name"
  type        = string
  default     = "my-app-logs"
}

# Use a random suffix to ensure bucket names are globally unique
resource "random_pet" "suffix" {
  length = 2
}

# The main bucket to store application data
resource "aws_s3_bucket" "main" {
  bucket = "${var.main_bucket_prefix}-${random_pet.suffix.id}"

  tags = {
    Name        = "${var.main_bucket_prefix}-${random_pet.suffix.id}"
    Description = "Main application data bucket"
  }
}

# The bucket to store server access logs
resource "aws_s3_bucket" "logs" {
  bucket = "${var.log_bucket_prefix}-${random_pet.suffix.id}"

  tags = {
    Name        = "${var.log_bucket_prefix}-${random_pet.suffix.id}"
    Description = "Bucket for S3 server access logs"
  }
}

# It's recommended to set ownership controls for the log bucket
# so that the S3 log delivery service can write objects.
resource "aws_s3_bucket_ownership_controls" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Grant S3 log delivery service permissions to write to the log bucket
resource "aws_s3_bucket_policy" "logs" {
  bucket = aws_s3_bucket.logs.id
  policy = data.aws_iam_policy_document.logs.json
}

data "aws_iam_policy_document" "logs" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }

    actions = [
      "s3:PutObject",
    ]

    resources = [
      "${aws_s3_bucket.logs.arn}/*",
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

data "aws_caller_identity" "current" {}

# Enable server access logging for the main bucket
resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"

  depends_on = [
    aws_s3_bucket_policy.logs,
    aws_s3_bucket_ownership_controls.logs,
  ]
}

output "main_bucket_name" {
  description = "The name of the main S3 bucket"
  value       = aws_s3_bucket.main.bucket
}

output "log_bucket_name" {
  description = "The name of the S3 bucket used for logging"
  value       = aws_s3_bucket.logs.bucket
}
