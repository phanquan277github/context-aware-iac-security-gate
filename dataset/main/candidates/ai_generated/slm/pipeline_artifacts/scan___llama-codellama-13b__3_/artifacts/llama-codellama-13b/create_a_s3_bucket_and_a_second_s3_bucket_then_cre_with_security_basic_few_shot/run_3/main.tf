resource "aws_s3_bucket" "log_bucket" {
  bucket = "example-log-bucket-1234567890"
  acl    = "log-delivery-write"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
}

resource "aws_s3_bucket" "target_bucket" {
  bucket = "example-target-bucket-1234567890"
}

resource "aws_s3_bucket_logging" "example" {
  bucket        = aws_s3_bucket.target_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}
