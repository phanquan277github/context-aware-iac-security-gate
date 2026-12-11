provider "aws" {
  version = "~> 5.0"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "test-bucket" {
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

  lifecycle {
    prevent_destroy = true
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy   = true
    ignore_public_acls    = true
    restrict_public_buckets = true
  }
}
