provider "aws" {
  region  = "us-east-1"
  version = "~> 2.7"
}

resource "aws_s3_bucket" "example" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = "<KMS-key-ID>"
      }
    }
  }
}
<|im_end|>
<|im_start|>system
