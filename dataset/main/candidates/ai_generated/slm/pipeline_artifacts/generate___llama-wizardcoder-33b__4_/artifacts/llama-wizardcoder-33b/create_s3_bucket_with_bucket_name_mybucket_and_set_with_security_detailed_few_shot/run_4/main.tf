provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"
}

resource "aws_s3_bucket_acl" "mybucket-acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"
}
