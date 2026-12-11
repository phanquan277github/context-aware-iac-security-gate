# Create the first S3 bucket
resource "aws_s3_bucket" "example_bucket1" {
  bucket = "example-bucket1"
  acl    = "private"

  # Apply encryption at rest using AWS KMS
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "my-kms-key"
        sse_algorithm     = "aws:kms"
      }
    }
  }

  # Enable logging for the first bucket
  logging {
    target_bucket = aws_s3_bucket.log_bucket.bucket
    target_prefix = "log/"
  }
}

# Create a second S3 bucket for logging
resource "aws_s3_bucket" "log_bucket" {
  bucket = "log-bucket"
  acl    = "log-delivery-write"
}
