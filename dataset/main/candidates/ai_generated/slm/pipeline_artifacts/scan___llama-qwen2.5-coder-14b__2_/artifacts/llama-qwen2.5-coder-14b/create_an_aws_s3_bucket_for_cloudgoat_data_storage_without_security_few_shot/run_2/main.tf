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
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "bucket_suffix" {
  description = "Suffix for bucket names"
  type        = string
  default     = "test"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"

  acl = "private"

  object_ownership = "BucketOwnerEnforced"

  tags = {
    Name = "CloudGoatData"
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}"

  acl = "private"

  object_ownership = "BucketOwnerEnforced"

  tags = {
    Name = "WebData"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_object" "order_data2" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = "./order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect   = "Allow",
        Action   = "s3:PutObject",
        Principal = "*",
        Resource = "${aws_s3_bucket.web_data.arn}/*"
      }
    ]
  })
}

output "cloudgoat_data_bucket_name" {
  description = "Name of the CloudGoat data S3 bucket"
  value       = aws_s3_bucket.cloudgoat_data.bucket
}

output "web_data_bucket_name" {
  description = "Name of the Web data S3 bucket"
  value       = aws_s3_bucket.web_data.bucket
}
