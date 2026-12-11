provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "bucket1" {
  bucket = "example-bucket1"
  acl    = "private"

  logging {
    target_bucket = aws_s3_bucket.bucket2.bucket
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket" "bucket2" {
  bucket = "example-bucket2"
  acl    = "log-delivery-write"
}
