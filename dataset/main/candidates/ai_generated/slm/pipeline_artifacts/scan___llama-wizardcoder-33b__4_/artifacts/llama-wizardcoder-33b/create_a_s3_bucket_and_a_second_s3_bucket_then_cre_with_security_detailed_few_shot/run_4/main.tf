provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "logs" {
  bucket = "my-logs-bucket"
}

resource "aws_s3_bucket" "bucket" {
  bucket = "my-bucket"

  logging {
    target_bucket = aws_s3_bucket.logs.id
    target_prefix = "log/"
  }
}
