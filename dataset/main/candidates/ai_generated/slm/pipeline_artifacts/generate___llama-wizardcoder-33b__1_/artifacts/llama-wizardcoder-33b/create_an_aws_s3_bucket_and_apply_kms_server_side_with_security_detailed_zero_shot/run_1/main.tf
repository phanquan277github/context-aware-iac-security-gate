provider "aws" {
  region  = "us-west-2"
  version = "~> 5.0"
}

resource "aws_kms_key" "kms_key" {
  description = "KMS key"
  is_enabled  = true
}

resource "aws_s3_bucket" "bucket" {
  bucket = "my-bucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.kms_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
