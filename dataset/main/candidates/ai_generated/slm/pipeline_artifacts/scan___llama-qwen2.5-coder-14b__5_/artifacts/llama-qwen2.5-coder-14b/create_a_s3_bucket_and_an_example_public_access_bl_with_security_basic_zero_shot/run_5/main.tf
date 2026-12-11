provider "aws" {
  required_version = "~> 4.0"
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-unique-bucket-name"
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
    target_bucket = "example-log-bucket"
    target_prefix = "log/"
  }

  tags = {
    Name        = "ExampleBucket"
    Environment = "Production"
  }
}

resource "aws_s3_bucket_public_access_block" "example_bucket_access_block" {
  bucket = aws_s3_bucket.example_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
