provider "aws" {
  region = var.region
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  acl                         = "private"
  versioning {
    enabled = true
  }

  object_lock_enabled_for_bucket = true
}

resource "aws_s3_bucket_object_lock_configuration" "mybucket_lock" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 365
    }
  }
}
