# This is a simple example of Terraform S3 bucket with KMS key

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "aws_kms_key.my_key.id"
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

resource "aws_kms_key" "my_key" {
  description = "Encrypts S3 Bucket"
  deletion_window_in_days = 10
}
