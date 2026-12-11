provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "primary_s3_bucket" {
  bucket = "primary-bucket-${terraform.workspace}"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.primary_bucket_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

resource "aws_s3_bucket" "log_s3_bucket" {
  bucket = "log-bucket-${terraform.workspace}"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.log_bucket_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

resource "aws_s3_bucket_logging" "primary_s3_bucket_logging" {
  bucket = aws_s3_bucket.primary_s3_bucket.id

  target_bucket = aws_s3_bucket.log_s3_bucket.id
  target_prefix = "log/"
}

resource "aws_kms_key" "primary_bucket_key" {
  description = "KMS key for primary bucket"
  deletion_window_in_days = 7
}

resource "aws_kms_key" "log_bucket_key" {
  description = "KMS key for log bucket"
  deletion_window_in_days = 7
}
