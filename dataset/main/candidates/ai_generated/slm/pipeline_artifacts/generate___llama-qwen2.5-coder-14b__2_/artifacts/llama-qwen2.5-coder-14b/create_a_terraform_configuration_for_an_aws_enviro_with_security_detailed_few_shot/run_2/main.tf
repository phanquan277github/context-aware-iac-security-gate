provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "my_kms_key" {
  description             = "My KMS Key for S3 Encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "my_s3_bucket" {
  bucket = "my-unique-s3-bucket-name"
  acl    = "private"

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "my-unique-s3-bucket-name-logs"
    target_prefix = "log/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.my_kms_key.arn
      }
    }
  }
}

resource "aws_s3_bucket_public_access_block" "my_s3_bucket_public_access_block" {
  bucket = aws_s3_bucket.my_s3_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
