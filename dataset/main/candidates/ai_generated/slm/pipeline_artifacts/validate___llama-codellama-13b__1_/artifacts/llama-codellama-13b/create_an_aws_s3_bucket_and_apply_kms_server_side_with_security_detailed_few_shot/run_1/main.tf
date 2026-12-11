resource "aws_s3_bucket" "example" {
  bucket = "example"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }

  versioning {
    enabled = true
  }

  lifecycle {
    prevent_destroy = true
  }

  logging {
    target_bucket = aws_s3_bucket.example_logs.id
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket" "example_logs" {
  bucket = "example-logs"
  acl    = "log-delivery-write"
}
