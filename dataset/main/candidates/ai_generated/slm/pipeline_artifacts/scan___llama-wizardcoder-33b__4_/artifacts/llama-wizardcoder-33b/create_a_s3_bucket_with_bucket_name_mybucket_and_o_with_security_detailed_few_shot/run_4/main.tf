provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "my_kms_key" {
  description = "My KMS Key"
  deletion_window_in_days = 7
  enable_key_rotation = true
}

resource "aws_s3_bucket" "my_s3_bucket" {
  bucket = "mybucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = aws_kms_key.my_kms_key.arn
      }
    }
  }
}
