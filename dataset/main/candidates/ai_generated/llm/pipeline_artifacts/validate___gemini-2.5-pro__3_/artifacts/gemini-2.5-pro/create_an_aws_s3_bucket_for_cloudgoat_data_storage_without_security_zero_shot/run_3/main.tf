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

#------------------------------------------------------------------------------
# VARIABLES
#------------------------------------------------------------------------------

variable "aws_region" {
  type        = string
  description = "The AWS region to deploy resources in."
  default     = "us-east-1"
}

variable "bucket_suffix" {
  type        = string
  description = "A suffix to append to the S3 bucket names for identification."
  default     = "test"
}

variable "local_file_path" {
  type        = string
  description = "The local file path for the 'order_data2.csv' file to be uploaded."
  # Note: You must create a file at this path for terraform apply to succeed.
  # Example: echo "id,product,quantity" > ./order_data2.csv
  default = "./order_data2.csv"
}

#------------------------------------------------------------------------------
# LOCALS
#------------------------------------------------------------------------------

locals {
  # Common tags to apply to all resources.
  common_tags = {
    Terraform   = "true"
    Project     = "CloudGoat"
    Environment = var.bucket_suffix
  }
}

#------------------------------------------------------------------------------
# DATA SOURCES
#------------------------------------------------------------------------------

data "aws_iam_policy_document" "web_data_put_policy" {
  statement {
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.web_data.arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

#------------------------------------------------------------------------------
# RESOURCES
#------------------------------------------------------------------------------

# S3 Bucket for CloudGoat internal data storage
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-storage-${var.bucket_suffix}"

  tags = local.common_tags
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data]

  bucket = aws_s3_bucket.cloudgoat_data.id
  acl    = "private"
}

# S3 Bucket for web data storage
resource "aws_s3_bucket" "web_data" {
  bucket = "cloudgoat-web-data-${var.bucket_suffix}"

  tags = local.common_tags
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = false # Set to false to allow the bucket policy
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = data.aws_iam_policy_document.web_data_put_policy.json
}

resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = var.local_file_path
  etag   = filemd5(var.local_file_path)

  tags = local.common_tags
}

#------------------------------------------------------------------------------
# OUTPUTS
#------------------------------------------------------------------------------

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

output "uploaded_object_key" {
  description = "The key of the uploaded object in the web data bucket."
  value       = aws_s3_object.order_data.key
}

output "uploaded_object_etag" {
  description = "The ETag of the uploaded object, used to trigger updates on file change."
  value       = aws_s3_object.order_data.etag
}
