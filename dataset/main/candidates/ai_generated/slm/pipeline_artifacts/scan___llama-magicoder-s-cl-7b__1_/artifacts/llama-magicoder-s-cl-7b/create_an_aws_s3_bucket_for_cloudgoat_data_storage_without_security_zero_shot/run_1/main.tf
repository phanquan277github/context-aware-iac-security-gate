terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  type        = string
  description = "Bucket name suffix"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-data-bucket-${var.bucket_suffix}"
  acl = "private"

  versioning {
    enabled = true
  }
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = "web-data-bucket-${var.bucket_suffix}"
  acl = "private"

  versioning {
    enabled = true
  }
}

data "local_file" "order_data" {
  filename = "/path/to/order_data2.csv"
}

resource "aws_s3_bucket_object" "upload_object" {
  bucket = aws_s3_bucket.web_bucket.id
  key    = "order_data2.csv"
  source = data.local_file.order_data.filename
}

resource "aws_s3_bucket_public_access_block" "web_bucket_access" {
  bucket = aws_s3_bucket.web_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "web_bucket_policy" {
  bucket = aws_s3_bucket.web_bucket.id
  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowPutObject",
      "Action": [
        "s3:PutObject"
      ],
      "Effect": "Allow",
      "Resource": [
        "${aws_s3_bucket.web_bucket.arn}/*"
      ],
      "Principal": "*"
    }
  ]
}
POLICY
}
