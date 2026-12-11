provider "aws" {
  region     = "us-west-2"  # change as per requirement
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"
  versioning {
    enabled = true
  }
}

resource "aws_s3_bucket_acl" "acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"
}
