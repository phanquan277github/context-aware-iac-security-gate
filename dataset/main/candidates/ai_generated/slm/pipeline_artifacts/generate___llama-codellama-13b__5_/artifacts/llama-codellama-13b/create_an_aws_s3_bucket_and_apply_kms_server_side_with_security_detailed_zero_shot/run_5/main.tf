provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "important-bucket" {
  bucket = "my-important-bucket"
}

resource "aws_kms_key" "important-key" {
  description = "my-important-key"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "important-bucket-encryption" {
  bucket = aws_s3_bucket.important-bucket.id
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.important-key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
