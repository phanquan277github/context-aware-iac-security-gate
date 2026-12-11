provider "aws" {
  version = "~> 3.0"
  region  = "us-west-2"
}

resource "aws_kms_key" "my_kms_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "my_secure_bucket" {
  bucket = "my-secure-bucket-${random_string.suffix.result}"
  acl    = "private"

  # Enable S3 bucket versioning
  versioning {
    enabled = true
  }

  # Enable S3 bucket logging
  logging {
    target_bucket = "my-s3-logs-bucket"
    target_prefix = "log/"
  }

  # Enable S3 bucket server-side encryption with KMS
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.my_kms_key.arn
      }
    }
  }

  # Enable block public access
  block_public_access {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket" "my_s3_logs_bucket" {
  bucket = "my-s3-logs-bucket-${random_string.suffix.result}"
  acl    = "log-delivery-write"

  # Enable S3 bucket versioning
  versioning {
    enabled = true
  }
}

resource "random_string" "suffix" {
  length  = 8
  special = false
}
