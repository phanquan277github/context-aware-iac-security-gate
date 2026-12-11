provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerPreferred"
    }
  }
}

resource "aws_s3_bucket_acl" "mybucket_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"

  depends_on = [
    aws_s3_bucket.mybucket.ownership_controls,
  ]
}
