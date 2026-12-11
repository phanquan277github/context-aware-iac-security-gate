provider "aws" {
  version = "~> 5.0"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "first_bucket" {
  bucket = "first-bucket-example"
}

resource "aws_s3_bucket" "second_bucket" {
  bucket = "second-bucket-example"
}

resource "aws_s3_bucket_logging" "logging" {
  bucket = aws_s3_bucket.first_bucket.id

  target_bucket = aws_s3_bucket.second_bucket.id
  target_prefix = "log/"
}
