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

variable "bucket_suffix" {
  description = "A suffix to append to the S3 bucket names for uniqueness."
  type        = string
  default     = "test"
}

variable "order_data_file_path" {
  description = "The local file path for the 'order_data2.csv' file to be uploaded."
  type        = string
}

data "aws_caller_identity" "current" {}

locals {
  # Using the account ID in bucket names helps ensure global uniqueness.
  cloudgoat_data_bucket_name = "cloudgoat-data-${data.aws_caller_identity.current.account_id}-${var.bucket_suffix}"
  web_data_bucket_name       = "web-data-${data.aws_caller_identity.current.account_id}-${var.bucket_suffix}"
}

# S3 bucket for CloudGoat data storage
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = local.cloudgoat_data_bucket_name

  tags = {
    Name        = "CloudGoat Data Storage"
    Environment = "Production"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# S3 bucket for web data storage
resource "aws_s3_bucket" "web_data" {
  bucket = local.web_data_bucket_name

  tags = {
    Name        = "Web Data Storage"
    Environment = "Production"
  }
}

# Upload order data object to the web data bucket
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = var.order_data_file_path
  etag   = filemd5(var.order_data_file_path)

  tags = {
    Name = "Order Data CSV"
  }
}

# Public access block configuration for the web data bucket
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = false # Must be false to allow the public bucket policy
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Data source to construct the IAM policy document
data "aws_iam_policy_document" "web_data_policy" {
  statement {
    sid    = "AllowPublicPutObject"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    actions = [
      "s3:PutObject",
    ]

    resources = [
      "${aws_s3_bucket.web_data.arn}/*",
    ]
  }
}

# Bucket policy allowing public PutObject access
resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = data.aws_iam_policy_document.web_data_policy.json

  depends_on = [aws_s3_bucket_public_access_block.web_data]
}

output "cloudgoat_data_bucket_id" {
  description = "The ID (name) of the S3 bucket for CloudGoat data."
  value       = aws_s3_bucket.cloudgoat_data.id
}

output "cloudgoat_data_bucket_arn" {
  description = "The ARN of the S3 bucket for CloudGoat data."
  value       = aws_s3_bucket.cloudgoat_data.arn
}

output "web_data_bucket_id" {
  description = "The ID (name) of the S3 bucket for web data."
  value       = aws_s3_bucket.web_data.id
}

output "web_data_bucket_arn" {
  description = "The ARN of the S3 bucket for web data."
  value       = aws_s3_bucket.web_data.arn
}

output "uploaded_object_s3_uri" {
  description = "The S3 URI of the uploaded order data object."
  value       = "s3://${aws_s3_bucket.web_data.id}/${aws_s3_object.order_data.key}"
}
