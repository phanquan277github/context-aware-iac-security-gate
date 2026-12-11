provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerPreferred"
    }
  }
}

resource "aws_s3_bucket_acl" "mybucket_acl" {
  bucket = aws_s3_bucket.mybucket.bucket
  acl    = "private"
}
