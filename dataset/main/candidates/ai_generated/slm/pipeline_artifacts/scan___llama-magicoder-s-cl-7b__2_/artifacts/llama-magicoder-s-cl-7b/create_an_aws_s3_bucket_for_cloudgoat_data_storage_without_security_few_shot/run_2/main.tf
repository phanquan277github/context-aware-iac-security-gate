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
  description = "Suffix for the bucket name"
  type        = string
  default     = "test"
}

variable "object_name" {
  description = "Name of the object to upload"
  type        = string
  default     = "order_data2.csv"
}

variable "object_local_path" {
  description = "Local path of the object to upload"
  type        = string
  default     = "./order_data2.csv"
}

resource "aws_s3_bucket" "data_bucket" {
  bucket = "cloudgoat${var.bucket_suffix}"
  acl    = "private"

  tags = {
    Name = "data_bucket"
  }
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = "web${var.bucket_suffix}"
  acl    = "public-read"

  tags = {
    Name = "web_bucket"
  }
}

resource "aws_s3_bucket_object" "main" {
  bucket     = aws_s3_bucket.web_bucket.bucket
  key        = var.object_name
  source     = var.object_local_path
  acl        = "public-read"
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.web_bucket.bucket

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.web_bucket.bucket

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowAllGetBucket",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_bucket.bucket}/*"
    }
  ]
}
POLICY
}

output "data_bucket_arn" {
  description = "ARN of the data bucket"
  value       = aws_s3_bucket.data_bucket.arn
}

output "web_bucket_arn" {
  description = "ARN of the web bucket"
  value       = aws_s3_bucket.web_bucket.arn
}
