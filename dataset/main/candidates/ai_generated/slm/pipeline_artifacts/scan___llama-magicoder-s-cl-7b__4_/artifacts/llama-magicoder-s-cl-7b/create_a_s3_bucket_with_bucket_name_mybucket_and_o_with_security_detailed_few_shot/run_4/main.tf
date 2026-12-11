provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "myBucket" {
  bucket = "mybucket"
  acl    = "private"

  lifecycle_rule {
    enabled                 = true
    abort_incomplete_multipart_upload_days = 3

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
