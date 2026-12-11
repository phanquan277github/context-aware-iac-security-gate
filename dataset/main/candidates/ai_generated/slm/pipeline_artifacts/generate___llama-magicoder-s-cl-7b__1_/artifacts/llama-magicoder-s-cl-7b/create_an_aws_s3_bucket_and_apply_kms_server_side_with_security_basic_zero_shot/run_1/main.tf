provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.my_key.key_id
        s3_canonical_user_owner_account_id = "111122223333"
      }
    }
  }
}

resource "aws_kms_key" "my_key" {
  description = "KMS key for S3 encryption"
}
