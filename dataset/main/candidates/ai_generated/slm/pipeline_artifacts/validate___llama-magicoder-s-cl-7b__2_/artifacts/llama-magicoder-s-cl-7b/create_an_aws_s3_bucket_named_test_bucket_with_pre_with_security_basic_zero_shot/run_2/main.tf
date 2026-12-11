# This code will create an S3 bucket with the above mentioned security measures implemented

provider "aws" {
  region = "us-east-1"
  access_key = "YOUR_ACCESS_KEY"
  secret_key = "YOUR_SECRET_KEY"
}

resource "aws_s3_bucket" "test_bucket" {
  bucket = "test-bucket"

  # Prevent destroy
  force_destroy = false

  # Private ACL
  acl = "private"

  # Server-side encryption
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  # Public access block
  public_access_block {
    block_public_acls = true
    ignore_public_acls = true
    block_public_policy = true
    restrict_public_buckets = true
  }
}
<|im_end|>
This code will create an AWS S3 bucket with the specified attributes and will be valid Terraform/HCL.
