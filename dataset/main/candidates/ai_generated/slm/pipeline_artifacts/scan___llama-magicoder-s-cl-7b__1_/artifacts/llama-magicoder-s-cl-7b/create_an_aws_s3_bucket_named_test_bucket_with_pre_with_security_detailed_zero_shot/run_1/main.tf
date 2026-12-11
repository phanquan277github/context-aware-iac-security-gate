provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "test_bucket" {
  bucket = "test-bucket"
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

  lifecycle_rule {
    abort_incomplete_multipart_upload_days = 3
    noncurrent_version_expiration {
      days = 30
    }
    noncurrent_version_transition {
      days    = 30
      storage_class = "STANDARD_IA"
    }
  }

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name = "test-bucket"
  }
}
