provider "aws" {
  region     = "us-west-2"
  access_key = "my-access-key"
  secret_key = "my-secret-key"
  version    = ">= 2.0"
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "my-example-bucket"
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-log-bucket"
}

resource "aws_s3_bucket_logging" "example_bucket_logging" {
  bucket = aws_s3_bucket.example_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}
