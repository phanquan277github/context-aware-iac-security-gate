resource "aws_s3_bucket" "secure_bucket" {
  bucket = "example-bucket-1"
  region = "us-east-1"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "example-bucket-2"
    target_prefix = "log/"
  }
}
