# Solution

provider "aws" {
  version = ">= 5.0"
}

terraform {
  required_providers {
    aws = ">= 5.0"
  }
  required_version = ">= 1.5.0"
}

resource "aws_s3_bucket" "test_bucket" {
  bucket = "test-bucket"
  acl    = "private"

  lifecycle_rule {
    id      = "prevent_destroy"
    enabled = true

    prevent_destroy = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  public_access_block {
    block_public_acls = true
    block_public_policy = true
    ignore_public_acls = true
    restrict_public_buckets = true
  }
}

output "bucket_name" {
  value = aws_s3_bucket.test_bucket.bucket
}
<|im_end|>
```
