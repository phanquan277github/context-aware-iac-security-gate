provider "aws" {
  region = "us-west-2"
  version = "~> 2.0"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        s3_bucket_key_enabled = true
      }
    }
  }

  logging {
    target_bucket = aws_s3_bucket.logbucket.id
    target_prefix  = "log/"
  }
}

resource "aws_s3_bucket" "logbucket" {
  bucket = "mylogbucket"
  acl    = "log-delivery-write"
}
