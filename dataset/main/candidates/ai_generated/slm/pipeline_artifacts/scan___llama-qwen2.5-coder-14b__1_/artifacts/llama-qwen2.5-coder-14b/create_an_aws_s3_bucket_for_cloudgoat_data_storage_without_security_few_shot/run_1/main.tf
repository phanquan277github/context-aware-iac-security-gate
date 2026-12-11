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
  description = "Suffix for the S3 bucket names"
  type        = string
  default     = "test"
}

variable "cloudgoat_bucket_name" {
  description = "Base name for the CloudGoat S3 bucket"
  type        = string
}

variable "web_bucket_name" {
  description = "Base name for the web data S3 bucket"
  type        = string
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "${var.cloudgoat_bucket_name}-${var.bucket_suffix}"

  acl    = "private"
  object_lock_enabled = true

  tags = {
    Name = "${var.cloudgoat_bucket_name}-${var.bucket_suffix}"
  }
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "${var.web_bucket_name}-${var.bucket_suffix}"

  acl    = "private"
  object_lock_enabled = true

  tags = {
    Name = "${var.web_bucket_name}-${var.bucket_suffix}"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  ignore_public_acls   = true
  block_public_acls    = true
  block_public_policy  = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_object" "order_data2" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = var.order_data2_csv_file_path
  acl    = "public-read"
}

resource "aws_s3_bucket_policy" "web_data" {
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

output "cloudgoat_bucket_arn" {
  description = "ARN of the CloudGoat S3 bucket"
  value       = aws_s3_bucket.cloudgoat_data.arn
}

output "web_bucket_arn" {
  description = "ARN of the web data S3 bucket"
  value       = aws_s3_bucket.web_data.arn
}
