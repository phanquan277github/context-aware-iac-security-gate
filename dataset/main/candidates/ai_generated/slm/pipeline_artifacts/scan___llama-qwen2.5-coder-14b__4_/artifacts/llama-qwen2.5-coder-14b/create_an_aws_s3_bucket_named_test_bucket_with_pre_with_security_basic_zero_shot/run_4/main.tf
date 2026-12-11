provider "aws" {
  region = "us-west-2"
  version = "~> 4.0"
}

resource "aws_s3_bucket" "test_bucket" {
  bucket = "test-bucket-unique-name"
  acl    = "private"
  force_destroy = false

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  # Public access block to restrict public access
  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}
