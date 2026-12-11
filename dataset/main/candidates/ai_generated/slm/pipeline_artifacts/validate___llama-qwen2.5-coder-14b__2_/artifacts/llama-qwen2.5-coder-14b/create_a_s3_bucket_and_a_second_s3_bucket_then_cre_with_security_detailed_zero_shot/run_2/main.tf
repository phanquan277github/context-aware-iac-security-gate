provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "source_bucket" {
  bucket = "example-source-bucket-${random_string.bucket_suffix.result}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.bucket_key.arn
      }
    }
  }
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "example-log-bucket-${random_string.bucket_suffix.result}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.log_key.arn
      }
    }
  }
}

resource "aws_kms_key" "bucket_key" {
  description = "KMS key for source bucket"
}

resource "aws_kms_key" "log_key" {
  description = "KMS key for log bucket"
}

resource "aws_s3_bucket_logging" "source_bucket_logging" {
  bucket = aws_s3_bucket.source_bucket.bucket

  target_bucket = aws_s3_bucket.log_bucket.bucket
  target_prefix = "log/"
}

resource "random_string" "bucket_suffix" {
  length  = 8
  special = false
}
