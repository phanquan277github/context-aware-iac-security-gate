provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
}

resource "aws_s3_bucket_acl" "private_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"
}
