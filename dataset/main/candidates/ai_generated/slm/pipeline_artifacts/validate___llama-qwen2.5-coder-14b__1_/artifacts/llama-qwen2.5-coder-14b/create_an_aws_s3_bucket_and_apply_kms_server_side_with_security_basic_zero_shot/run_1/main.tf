provider "aws" {
  version = "~> 4.0"
  region  = "us-west-2"
}

resource "aws_kms_key" "my_kms_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "my_secure_bucket" {
  bucket = "my-secure-bucket-${random_string.bucket_suffix.result}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.my_kms_key.arn
      }
    }
  }

  versioning {
    enabled = true
  }

  logging {
    target_bucket = aws_s3_bucket.logging_bucket.bucket
    target_prefix = "log/"
  }

  block_public_access {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }

  tags = {
    Name        = "My Secure Bucket"
    Environment = "production"
  }
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "my-secure-bucket-logs-${random_string.bucket_suffix.result}"
  acl    = "log-delivery-write"

  versioning {
    enabled = true
  }

  tags = {
    Name        = "My Secure Bucket Logs"
    Environment = "production"
  }
}

resource "random_string" "bucket_suffix" {
  length  = 8
  special = false
}
