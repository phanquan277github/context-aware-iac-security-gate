provider "aws" {
  region = "us-west-2"
}

# S3 Bucket
resource "aws_s3_bucket" "example_bucket" {
  bucket = "my-example-bucket"
}

# Second S3 Bucket
resource "aws_s3_bucket" "example_log_bucket" {
  bucket = "my-example-log-bucket"
}

# Logging Resource
resource "aws_s3_bucket_logging" "example_logging" {
  bucket        = aws_s3_bucket.example_bucket.id
  target_bucket = aws_s3_bucket.example_log_bucket.id
  target_prefix = "log/"
}
