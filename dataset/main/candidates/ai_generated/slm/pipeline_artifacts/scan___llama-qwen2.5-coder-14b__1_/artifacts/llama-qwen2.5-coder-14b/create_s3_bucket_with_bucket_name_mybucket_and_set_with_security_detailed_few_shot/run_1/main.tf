provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  object_ownership = "BucketOwnerPreferred"

  logging {
    target_bucket = "mybucket-logs"
    target_prefix = "log/"
  }

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.mykey.key_id
      }
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_kms_key" "mykey" {
  description             = "My KMS Key"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

resource "aws_s3_bucket_acl" "mybucket_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"

  depends_on = [aws_s3_bucket.mybucket]
}
