terraform {
  required_version = ">=1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">=5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "bucket1" {
  bucket = "my-first-bucket"
}

resource "aws_s3_bucket" "bucket2" {
  bucket = "my-second-bucket"
}

resource "aws_s3_bucket_acl" "bucket1_acl" {
  bucket = aws_s3_bucket.bucket1.id
  acl    = "private"
}

resource "aws_s3_bucket_acl" "bucket2_acl" {
  bucket = aws_s3_bucket.bucket2.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_logging" "bucket1_logging" {
  bucket = aws_s3_bucket.bucket1.id

  target_bucket = aws_s3_bucket.bucket2.id
  target_prefix = "log/"
}
