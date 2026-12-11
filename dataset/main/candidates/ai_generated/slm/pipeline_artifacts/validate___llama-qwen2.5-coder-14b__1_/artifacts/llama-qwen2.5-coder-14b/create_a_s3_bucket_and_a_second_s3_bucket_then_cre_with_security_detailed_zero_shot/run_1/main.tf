provider "aws" {
  version = "5.x"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "data_bucket" {
  bucket = "data-bucket-${random_string.data_bucket_suffix.result}"
  acl    = "private"

  logging {
    target_bucket = aws_s3_bucket.log_bucket.bucket
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "log-bucket-${random_string.log_bucket_suffix.result}"
  acl    = "log-delivery-write"
}

resource "random_string" "data_bucket_suffix" {
  length  = 8
  special = false
}

resource "random_string" "log_bucket_suffix" {
  length  = 8
  special = false
}
