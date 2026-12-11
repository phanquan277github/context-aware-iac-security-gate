provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "bucket1" {
  bucket = "my-first-bucket"
  acl    = "private"

  logging {
    target_bucket = aws_s3_bucket.bucket2.bucket
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket" "bucket2" {
  bucket = "my-second-bucket"
  acl    = "private"
}

resource "aws_s3_bucket_public_access_block" "bucket1_public_access_block" {
  bucket                  = aws_s3_bucket.bucket1.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_public_access_block" "bucket2_public_access_block" {
  bucket                  = aws_s3_bucket.bucket2.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
