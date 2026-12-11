provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "example_key" {
  description         = "Key used for S3 bucket encryption"
  deletion_window_in_days = 7

  tags = {
    Name = "example-key"
  }
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "my-bucket"
  acl    = "private"

  tags = {
    Name = "example-bucket"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example" {
  bucket = aws_s3_bucket.example_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.example_key.arn
      s3_bucket_key_enabled = true
    }
  }
}
