# Provider configuration
provider "aws" {
  region  = "us-west-2"
  profile = "your_profile"
}

# S3 bucket 1
resource "aws_s3_bucket" "bucket1" {
  bucket = "bucket1"
  acl    = "private"
}

# S3 bucket 2
resource "aws_s3_bucket" "bucket2" {
  bucket = "bucket2"
  acl    = "private"
}

# Logging for bucket 1 to bucket 2
resource "aws_s3_bucket_logging" "bucket_logging" {
  bucket = aws_s3_bucket.bucket1.id

  logging {
    target_bucket = aws_s3_bucket.bucket2.id
    target_prefix = "log/"
  }
}
