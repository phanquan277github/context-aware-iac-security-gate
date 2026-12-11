provider "aws" {
  region     = "us-west-2"
  access_key = "my-access-key"
  secret_key = "my-secret-key"
}

resource "aws_s3_bucket" "bucket1" {
  bucket = "bucket1-name"
}

resource "aws_s3_bucket" "bucket2" {
  bucket = "bucket2-name"
}

resource "aws_s3_bucket_logging" "bucket1_logs" {
  bucket        = aws_s3_bucket.bucket1.id
  target_bucket = aws_s3_bucket.bucket2.id
  target_prefix = "log/"
}
