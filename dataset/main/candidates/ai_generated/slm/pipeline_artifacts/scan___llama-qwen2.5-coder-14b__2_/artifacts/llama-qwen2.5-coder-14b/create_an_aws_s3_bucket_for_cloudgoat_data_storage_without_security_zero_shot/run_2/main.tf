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
  region = "us-east-1"
}

variable "bucket_suffix" {
  type        = string
  description = "Suffix to append to the S3 bucket names"
  default     = "test"
}

resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "ObjectWriter"
    }
  }
}

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"

  public_access_block {
    ignore_public_acls       = true
    block_public_acls        = true
    block_public_policy      = true
    restrict_public_buckets  = true
  }
}

resource "aws_s3_bucket_object" "order_data_csv" {
  bucket = aws_s3_bucket.web_data_storage.bucket
  key    = "order_data2.csv"
  source = "path/to/local/order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_storage.bucket

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = "s3:PutObject",
        Principal = "*",
        Resource = "${aws_s3_bucket.web_data_storage.arn}/*"
      }
    ]
  })
}

output "cloudgoat_data_bucket_name" {
  description = "The name of the CloudGoat data storage bucket"
  value       = aws_s3_bucket.cloudgoat_data_storage.bucket
}

output "web_data_bucket_name" {
  description = "The name of the web data storage bucket"
  value       = aws_s3_bucket.web_data_storage.bucket
}
