# Terraform Configuration
provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "example" {
  description             = "My key"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "example" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example.arn
        s3_canonical_user_owner_account_id = "123456789012"
      }
    }
  }
}
<|im_end|>
