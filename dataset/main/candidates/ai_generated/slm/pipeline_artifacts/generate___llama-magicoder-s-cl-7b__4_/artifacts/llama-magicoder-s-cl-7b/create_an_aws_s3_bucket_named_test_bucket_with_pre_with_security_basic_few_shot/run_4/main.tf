provider "aws" {
  region = "region_name"
  access_key = "access_key"
  secret_key = "secret_key"
}

resource "aws_s3_bucket" "secure_bucket" {
  bucket = "test-bucket"
  acl = "private"
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  lifecycle_rule {
    enabled = true
    abort_incomplete_multipart_upload_days = 3
    expiration {
      days = 7
    }
  }

  public_access_block_configuration {
    block_all_public_access = true
  }

  tags = {
    name = "test-bucket"
  }
}
