provider "aws" {
  region     = "us-west-2"
  access_key = "my-access-key"
  secret_key = "my-secret-key"
}

resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket"
  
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

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy    = true
    ignore_public_acls     = true
    restrict_public_buckets = true
  }

  acl = "private"
}
