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

resource "aws_s3_bucket" "main" {
  bucket = "${var.bucket_suffix}-for-cloud-goat-data"

  acl    = "private"
  region = "us-east-1"

  tags = {
    Name = "cloud-goat-data-bucket"
  }
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = "${var.bucket_suffix}-for-web-data"

  acl    = "private"
  region = "us-east-1"

  tags = {
    Name = "web-data-bucket"
  }
}

resource "aws_s3_bucket_object" "order_data2" {
  bucket = aws_s3_bucket.web_bucket.bucket
  key    = "order_data2.csv"
  source = "/path/to/local/file"
}

resource "aws_s3_bucket_public_access_block" "web_block" {
  bucket = aws_s3_bucket.web_bucket.id

  block_public_acls   = true
  block_public_policy = true
  ignore_public_acls  = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "web_bucket_policy" {
  bucket = aws_s3_bucket.web_bucket.id
  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [{
    "Action": "s3:PutObject",
    "Effect": "Allow",
    "Resource": "${aws_s3_bucket.web_bucket.arn}/*",
    "Principal": {
      "AWS": "*"
    }
  }]
}
POLICY
}
