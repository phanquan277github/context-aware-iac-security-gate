terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
    local = {
      source  = "hashicorp/local"
      version = ">= 2.0"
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

variable "bucket_suffix" {
  description = "Suffix to be appended to bucket names."
  type        = string
  default     = "test"
}

variable "object_file_name" {
  description = "The name of the object to upload."
  type        = string
  default     = "order_data2.csv"
}

# Use a random string to ensure bucket names are globally unique
resource "random_string" "bucket_prefix" {
  length  = 8
  special = false
  upper   = false
}

# Create a dummy file locally to be used as the source for the S3 object
resource "local_file" "order_data" {
  content  = "order_id,customer_id,product_id,quantity,price\n1,101,201,2,50.00\n2,102,202,1,75.50"
  filename = "${path.module}/${var.object_file_name}"
}

# --- CloudGoat Data Bucket Resources ---

# S3 bucket for CloudGoat data storage
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${random_string.bucket_prefix.result}-${var.bucket_suffix}"

  tags = {
    Name        = "CloudGoat Data Storage"
    Environment = "Test"
    ManagedBy   = "Terraform"
  }
}

# Set the ACL for the CloudGoat data bucket to private
resource "aws_s3_bucket_acl" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  acl    = "private"
}

# Configure bucket ownership controls for the CloudGoat data bucket
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# --- Web Data Bucket Resources ---

# S3 bucket for web data storage
resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${random_string.bucket_prefix.result}-${var.bucket_suffix}"

  tags = {
    Name        = "Web Data Storage"
    Environment = "Test"
    ManagedBy   = "Terraform"
  }
}

# Upload a CSV file to the web data bucket
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = var.object_file_name
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)
}

# Configure public access block settings for the web data bucket
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = false # Set to false to allow the bucket policy
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Data source to construct the bucket policy document
data "aws_iam_policy_document" "web_data_put_policy" {
  statement {
    sid    = "AllowPublicPut"
    effect = "Allow"
    principals {
      type        = "*"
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

# Attach the bucket policy to the web data bucket
resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = data.aws_iam_policy_document.web_data_put_policy.json

  depends_on = [aws_s3_bucket_public_access_block.web_data]
}

# --- Outputs ---

output "cloudgoat_data_bucket_name" {
  description = "The name of the S3 bucket for CloudGoat data."
  value       = aws_s3_bucket.cloudgoat_data.bucket
}

output "web_data_bucket_name" {
  description = "The name of the S3 bucket for web data."
  value       = aws_s3_bucket.web_data.bucket
}

output "web_data_object_url" {
  description = "The URL of the uploaded object in the web data bucket."
  value       = "s3://${aws_s3_bucket.web_data.bucket}/${aws_s3_object.order_data.key}"
}
