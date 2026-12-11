provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "source_bucket" {
  bucket = "source-bucket-${random_string.bucket_suffix.result}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.source_bucket_kms.key_id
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
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "logging-bucket-${random_string.bucket_suffix.result}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.logging_bucket_kms.key_id
      }
    }
  }

  versioning {
    enabled = true
  }
}

resource "aws_kms_key" "source_bucket_kms" {
  description = "KMS key for source bucket"
  deletion_window_in_days = 30
}

resource "aws_kms_key" "logging_bucket_kms" {
  description = "KMS key for logging bucket"
  deletion_window_in_days = 30
}

resource "random_string" "bucket_suffix" {
  length  = 8
  special = false
}
