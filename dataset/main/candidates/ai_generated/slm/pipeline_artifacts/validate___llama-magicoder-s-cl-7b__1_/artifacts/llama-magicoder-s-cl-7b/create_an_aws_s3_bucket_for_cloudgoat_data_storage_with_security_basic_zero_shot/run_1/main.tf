terraform {
  required_version = "~> 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws",
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "bucket_objectwriter" {
  bucket = "bucket-objectwriter-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }
}

resource "aws_s3_bucket" "bucket_web" {
  bucket = "bucket-web-${var.bucket_suffix}"
  acl    = "public-read"

  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }

  lifecycle_rule {
    id      = "delete_old_versions"
    enabled = true

    noncurrent_version_transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    noncurrent_version_expiration {
      days = 90
    }
  }

  bucket_policy = <<POLICY
{
  "Version": "2012-10-17",
  "Id": "PutObjectPolicy",
  "Statement": [
    {
      "Sid": "AllowPutObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.bucket_web.id}/*"
    }
  ]
}
POLICY
}

resource "aws_s3_bucket_object" "object_web" {
  bucket = aws_s3_bucket.bucket_web.id
  key    = "order_data2.csv"
  source = "order_data2.csv"
}

variable "bucket_suffix" {
  description = "Suffix for the bucket name"
  type        = string
}
