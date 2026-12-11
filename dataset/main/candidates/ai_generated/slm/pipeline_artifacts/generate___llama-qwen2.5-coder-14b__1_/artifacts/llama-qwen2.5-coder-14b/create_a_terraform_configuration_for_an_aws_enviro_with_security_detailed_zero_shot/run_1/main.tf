provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "my_kms_key" {
  description             = "My KMS Key for S3 Encryption"
  deletion_window_in_days = 30
  key_usage               = "ENCRYPT_DECRYPT"
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "my_s3_bucket" {
  bucket = "my-secure-s3-bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "my_s3_bucket_encryption" {
  bucket = aws_s3_bucket.my_s3_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.my_kms_key.arn
    }
  }
}
