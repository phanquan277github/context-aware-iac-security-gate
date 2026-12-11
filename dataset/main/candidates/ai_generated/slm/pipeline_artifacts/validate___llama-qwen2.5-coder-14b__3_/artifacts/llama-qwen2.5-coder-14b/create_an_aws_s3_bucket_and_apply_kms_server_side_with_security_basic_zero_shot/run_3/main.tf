provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "my_kms_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-secure-bucket"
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
    target_bucket = "my-logging-bucket"
    target_prefix = "log/"
  }

  tags = {
    Name        = "My Secure Bucket"
    Environment = "production"
  }
}

resource "aws_s3_bucket_public_access_block" "my_bucket_public_access_block" {
  bucket = aws_s3_bucket.my_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
