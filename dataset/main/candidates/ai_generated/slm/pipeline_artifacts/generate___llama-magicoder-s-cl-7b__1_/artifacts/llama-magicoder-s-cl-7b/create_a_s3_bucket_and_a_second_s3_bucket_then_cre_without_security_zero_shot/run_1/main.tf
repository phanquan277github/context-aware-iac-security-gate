terraform {
  required_providers {
    aws = {
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "bucket_name1" {
  bucket = "bucket1"
}

resource "aws_s3_bucket" "bucket_name2" {
  bucket = "bucket2"
}

resource "aws_s3_bucket_logging" "logging" {
  bucket = aws_s3_bucket.bucket_name1.id

  target_bucket = aws_s3_bucket.bucket_name2.id
  target_prefix = "log/"
}
