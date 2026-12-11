Terraform Version: 1.5.0
AWS Provider Version: 5.0

provider "aws" {
  version = "~> 5.0"
  region  = "us-east-1"
}

variable "bucket_suffix" {
  description = "Suffix for the bucket name"
  type        = string
  default     = "test"
}

data "aws_region" "current" {}

resource "aws_s3_bucket" "bucket1" {
  bucket = "bucket1-${var.bucket_suffix}"
  acl    = "private"

  lifecycle_rule {
    enabled = true
    abort_incomplete_multipart_upload_days = 1
    noncurrent_version_expiration {
      days = 30
    }
  }

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "AES256"
      }
    }
  }
}

resource "aws_s3_bucket" "bucket2" {
  bucket = "bucket2-${var.bucket_suffix}"
  acl    = "public-read"

  public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }

  bucket_policy = <<POLICY
  {
    "Version": "2012-10-17",
    "Statement": [
      {
        "Sid": "AllowPutObject",
        "Effect": "Allow",
        "Principal": "*",
        "Action": ["s3:PutObject"],
        "Resource": ["arn:aws:s3:::bucket2-${var.bucket_suffix}/*"]
      }
    ]
  }
  POLICY
}

resource "aws_s3_bucket_object" "object" {
  bucket = aws_s3_bucket.bucket2.id
  key    = "order_data2.csv"
  source = "order_data2.csv"
}
<|im_end|>
