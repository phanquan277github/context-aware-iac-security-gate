terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "The AWS region where resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "bucket_suffix" {
  description = "A suffix to append to the S3 bucket names for uniqueness."
  type        = string
  default     = "test"
}

variable "local_file_path" {
  description = "The local file path for the object to be uploaded to the web data bucket."
  type        = string
  default     = "order_data2.csv"
}

resource "random_pet" "unique_suffix" {
  length    = 2
  separator = "-"
}

locals {
  common_suffix = "${var.bucket_suffix}-${random_pet.unique_suffix.id}"
}

# --- CloudGoat Data Storage Bucket ---

resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "cloudgoat-data-storage-${local.common_suffix}"
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data_storage" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data_storage]
  bucket     = aws_s3_bucket.cloudgoat_data_storage.id
  acl        = "private"
}

# --- Web Data Storage Bucket ---

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-storage-${local.common_suffix}"
}

resource "aws_s3_bucket_public_access_block" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id

  block_public_acls       = true
  block_public_policy     = false # Must be false to allow the bucket policy
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_object" "web_data_object" {
  bucket = aws_s3_bucket.web_data_storage.id
  key    = "order_data2.csv"
  source = var.local_file_path
  etag   = fileexists(var.local_file_path) ? filemd5(var.local_file_path) : null
}

data "aws_iam_policy_document" "web_data_put_policy" {
  statement {
    effect = "Allow"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.web_data_storage.arn}/*"]
  }
}

resource "aws_s3_bucket_policy" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id
  policy = data.aws_iam_policy_document.web_data_put_policy.json

  depends_on = [aws_s3_bucket_public_access_block.web_data_storage]
}

# --- Outputs ---

output "cloudgoat_bucket_name" {
  description = "The name of the S3 bucket for CloudGoat data storage."
  value       = aws_s3_bucket.cloudgoat_data_storage.id
}

output "cloudgoat_bucket_arn" {
  description = "The ARN of the S3 bucket for CloudGoat data storage."
  value       = aws_s3_bucket.cloudgoat_data_storage.arn
}

output "web_data_bucket_name" {
  description = "The name of the S3 bucket for web data storage."
  value       = aws_s3_bucket.web_data_storage.id
}

output "web_data_bucket_arn" {
  description = "The ARN of the S3 bucket for web data storage."
  value       = aws_s3_bucket.web_data_storage.arn
}

output "uploaded_object_url" {
  description = "The URL of the object uploaded to the web data bucket."
  value       = "s3://${aws_s3_bucket.web_data_storage.id}/${aws_s3_object.web_data_object.key}"
}
