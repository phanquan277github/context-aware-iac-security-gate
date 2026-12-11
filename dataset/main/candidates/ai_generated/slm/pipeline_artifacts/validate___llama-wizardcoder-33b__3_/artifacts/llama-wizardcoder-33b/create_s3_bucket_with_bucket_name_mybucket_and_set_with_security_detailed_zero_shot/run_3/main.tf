provider "aws" {
  region = "us-west-2"
  version = "~> 2.45"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"
}

resource "aws_s3_bucket_acl" "private_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"
}
