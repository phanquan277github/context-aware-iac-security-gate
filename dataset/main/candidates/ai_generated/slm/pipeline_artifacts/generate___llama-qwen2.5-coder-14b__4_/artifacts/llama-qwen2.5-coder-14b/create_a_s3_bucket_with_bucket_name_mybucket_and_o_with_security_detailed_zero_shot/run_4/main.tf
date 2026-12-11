provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "mybucket_object_lock" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    default_retention {
      mode  = "COMPLIANCE"
      days  = 365
    }
  }
}
