provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "example_bucket1" {
  bucket = "example-bucket-1"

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
}

resource "aws_s3_bucket" "example_bucket2" {
  bucket = "example-bucket-2"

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
}

resource "aws_s3_bucket_logging" "example_bucket_logging" {
  bucket = aws_s3_bucket.example_bucket1.id

  target_bucket = aws_s3_bucket.example_bucket2.id
  target_prefix = "log/"
}
