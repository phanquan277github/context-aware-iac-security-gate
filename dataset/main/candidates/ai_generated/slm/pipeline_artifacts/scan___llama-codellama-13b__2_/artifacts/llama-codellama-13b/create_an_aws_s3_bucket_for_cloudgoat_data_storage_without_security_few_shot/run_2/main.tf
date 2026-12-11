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

resource "aws_s3_bucket" "data" {
  bucket = "${var.bucket_suffix}-data-bucket"
  acl    = "private"

  tags = {
    Name = "${var.bucket_suffix}-data-bucket"
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "${var.bucket_suffix}-web-data-bucket"
  acl    = "private"

  tags = {
    Name = "${var.bucket_suffix}-web-data-bucket"
  }
}

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = "/Users/username/Downloads/order_data2.csv"
  acl    = "private"

  tags = {
    Name = "order_data2.csv"
  }
}

resource "aws_s3_bucket_public_access_block" "data" {
  bucket                  = aws_s3_bucket.data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket                  = aws_s3_bucket.web_data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = <<-POLICY
    {
      "Version": "2012-10-17",
      "Statement": [
        {
          "Sid": "AllowPutObject",
          "Effect": "Allow",
          "Action": "s3:PutObject",
          "Principal": "*",
          "Resource": "arn:aws:s3:::${var.bucket_suffix}-web-data-bucket/*"
        }
      ]
    }
  POLICY
}
