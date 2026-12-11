provider "aws" {
  version = "~> 3.0"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "example" {
  bucket = "mybucket"
  acl    = "private"
}

resource "aws_s3_bucket_acl" "example" {
  bucket = aws_s3_bucket.example.id
  acl    = "private"
}
