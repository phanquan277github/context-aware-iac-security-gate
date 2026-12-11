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
  region = "us-west-2"  # Set your AWS region here
}

variable "bucket_suffix" {
  description = "Bucket suffix to add to the bucket name"
  type        = string
  default     = "test"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"

  acl     = "private"

  ownership_controls {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"

  acl     = "private"

  ownership_controls {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data_bucket.bucket}/*"
    }
  ]
}
POLICY
}

resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.bucket
  key    = "order_data2.csv"
  source = "./order_data2.csv"  # Local file path to the object
}
