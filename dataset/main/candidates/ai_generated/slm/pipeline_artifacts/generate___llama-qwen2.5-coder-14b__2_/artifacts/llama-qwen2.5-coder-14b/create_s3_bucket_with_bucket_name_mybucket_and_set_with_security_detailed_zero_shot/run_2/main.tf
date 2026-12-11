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

  acl = "private"

  versioning {
    enabled = true
  }
}

resource "aws_s3_bucket_acl" "mybucket_acl" {
  depends_on = [aws_s3_bucket.mybucket]

  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"
}
