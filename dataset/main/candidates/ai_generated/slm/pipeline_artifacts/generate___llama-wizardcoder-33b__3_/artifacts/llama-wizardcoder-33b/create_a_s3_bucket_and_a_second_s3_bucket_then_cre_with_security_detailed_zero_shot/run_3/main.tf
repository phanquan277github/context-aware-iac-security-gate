provider "aws" {
  version = "~> 5.0"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "main_bucket" {
  bucket = "my-main-bucket"
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-log-bucket"
}

resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}
