provider "aws" {
  version = "~> 4.0"
  region  = "us-west-2"
}

resource "aws_kms_key" "s3_encryption_key" {
  description = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 30
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-secure-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = aws_kms_key.s3_encryption_key.arn
      }
    }
  }

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "example-bucket-logs"
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket_public_access_block" "example_bucket" {
  bucket = aws_s3_bucket.example_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
