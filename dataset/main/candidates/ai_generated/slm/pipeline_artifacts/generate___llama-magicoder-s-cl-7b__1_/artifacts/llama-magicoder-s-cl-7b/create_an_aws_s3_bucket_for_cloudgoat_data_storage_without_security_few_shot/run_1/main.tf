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

resource "aws_s3_bucket" "order_writer" {
  bucket = "cloudgoat-order-data-${var.bucket_suffix}"

  acl           = "private"
  force_destroy = true

  tags = {
    Name = "Order Data Bucket"
  }
}

resource "aws_s3_bucket" "website" {
  bucket = "cloudgoat-web-data-${var.bucket_suffix}"

  acl           = "private"
  force_destroy = true

  tags = {
    Name = "Web Data Bucket"
  }
}

resource "aws_s3_bucket_object" "website_data" {
  bucket     = aws_s3_bucket.website.bucket
  key        = "order_data2.csv"
  source     = "/path/to/order_data2.csv"
  # Additional attributes can be set...
}

resource "aws_s3_bucket_public_access_block" "website" {
  bucket = aws_s3_bucket.website.bucket

  block_public_acls       = true
  block_public_policies   = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "website" {
  bucket = aws_s3_bucket.website.bucket

  policy = jsonencode({
    "Version": "2012-10-17",
    "Statement": [
      {
        "Action": "s3:PutObject",
        "Effect": "Allow",
        "Resource": "${aws_s3_bucket.website.arn}/*",
        "Principal": "*"
      }
    ]
  })
}
