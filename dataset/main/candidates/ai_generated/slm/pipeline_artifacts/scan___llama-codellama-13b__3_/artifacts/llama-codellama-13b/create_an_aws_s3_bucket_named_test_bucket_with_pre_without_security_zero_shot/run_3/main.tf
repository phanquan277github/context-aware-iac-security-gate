---

provider "aws" {
  region = "us-west-1"
}

resource "aws_s3_bucket" "test-bucket" {
  bucket_prefix = "test-bucket"
  acl           = "private"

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
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}

output "bucket_name" {
  value = aws_s3_bucket.test-bucket.bucket
}
<|im_end|>
