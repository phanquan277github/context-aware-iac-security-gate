provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "s3_kms_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "secure_bucket" {
  bucket = "my-secure-bucket-${random_string.suffix.result}"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.s3_kms_key.arn
      }
    }
  }

  acl                         = "private"
  versioning {
    enabled = true
  }

  logging {
    target_bucket = "my-logging-bucket"
    target_prefix = "s3-logs/"
  }

  tags = {
    Name = "SecureBucket"
  }
}

resource "random_string" "suffix" {
  length  = 8
  special = false
}
