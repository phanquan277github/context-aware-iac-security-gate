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

variable "bucket_suffix" {
  description = "Suffix appended to bucket names."
  type        = string
  default     = "test"
}

variable "order_data_file_path" {
  description = "Local path to the order_data2.csv file to upload to the web data bucket."
  type        = string
  default     = "./order_data2.csv"
}

locals {
  cloudgoat_data_bucket_name = "cloudgoat-data-${var.bucket_suffix}"
  web_data_bucket_name       = "cloudgoat-web-data-${var.bucket_suffix}"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = local.cloudgoat_data_bucket_name
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  acl    = "private"

  depends_on = [
    aws_s3_bucket_ownership_controls.cloudgoat_data
  ]
}

resource "aws_s3_bucket" "web_data" {
  bucket = local.web_data_bucket_name
}

resource "aws_s3_bucket_ownership_controls" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  acl    = "private"

  depends_on = [
    aws_s3_bucket_ownership_controls.web_data
  ]
}

resource "aws_s3_object" "order_data2_csv" {
  bucket       = aws_s3_bucket.web_data.id
  key          = "order_data2.csv"
  source       = var.order_data_file_path
  content_type = "text/csv"
  etag         = filemd5(var.order_data_file_path)
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  ignore_public_acls      = true
  restrict_public_buckets = true
  block_public_policy     = false
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowPutObjectForAllPrincipals"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.web_data.arn}/*"
      }
    ]
  })
}

output "cloudgoat_data_bucket_name" {
  description = "Name of the CloudGoat data S3 bucket."
  value       = aws_s3_bucket.cloudgoat_data.bucket
}

output "web_data_bucket_name" {
  description = "Name of the web data S3 bucket."
  value       = aws_s3_bucket.web_data.bucket
}

output "web_data_object_key" {
  description = "Object key uploaded to the web data bucket."
  value       = aws_s3_object.order_data2_csv.key
}
