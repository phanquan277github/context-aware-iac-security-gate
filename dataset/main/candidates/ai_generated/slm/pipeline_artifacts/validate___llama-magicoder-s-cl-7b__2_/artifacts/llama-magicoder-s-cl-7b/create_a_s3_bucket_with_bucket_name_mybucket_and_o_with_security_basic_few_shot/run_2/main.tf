resource "aws_s3_bucket" "secure_bucket" {
  bucket = "mybucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "your-kms-key-id"
        sse_algorithm     = "aws:kms"
      }
    }
  }

  versioning {
    enabled = true
  }

  tags = {
    "Name" = "mybucket"
  }
}
