provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "example" {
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

  versioning {
    enabled = true
  }

  public_access_block_configuration {
    block_all_public_access = true
  }
}
<|im_end|>
