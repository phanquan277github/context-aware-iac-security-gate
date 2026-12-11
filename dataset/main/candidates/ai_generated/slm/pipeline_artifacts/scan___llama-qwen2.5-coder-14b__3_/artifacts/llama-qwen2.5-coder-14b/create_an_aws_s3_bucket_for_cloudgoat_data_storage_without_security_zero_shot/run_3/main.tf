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
  region = "us-west-2"
}

variable "bucket_suffix" {
  type        = string
  description = "Suffix to append to the bucket names"
  default     = "test"
}

variable "web_data_bucket_object_path" {
  type        = string
  description = "Local file path for the object to upload to the web data bucket"
  default     = "path/to/order_data2.csv"
}

locals {
  cloudgoat_bucket_name = "cloudgoat-${var.bucket_suffix}"
  web_data_bucket_name   = "web-data-${var.bucket_suffix}"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = local.cloudgoat_bucket_name
  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "ObjectWriter"
    }
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = local.web_data_bucket_name
  acl    = "private"

  public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }

  versioning {
    enabled = true
  }
}

resource "aws_s3_object" "web_data_object" {
  bucket = aws_s3_bucket.web_data_bucket.bucket
  key    = "order_data2.csv"
  source = var.web_data_bucket_object_path
  acl    = "public-read"
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "s3:PutObject"
        Effect = "Allow"
        Principal = "*"
        Resource = [
          "${aws_s3_bucket.web_data_bucket.arn}/*"
        ]
      }
    ]
  })
}

output "cloudgoat_bucket_name" {
  description = "The name of the CloudGoat S3 bucket"
  value       = aws_s3_bucket.cloudgoat_bucket.bucket
}

output "web_data_bucket_name" {
  description = "The name of the web data S3 bucket"
  value       = aws_s3_bucket.web_data_bucket.bucket
}

output "web_data_object_url" {
  description = "The URL of the uploaded object in the web data bucket"
  value       = "https://${aws_s3_bucket.web_data_bucket.bucket}.s3.amazonaws.com/order_data2.csv"
}
