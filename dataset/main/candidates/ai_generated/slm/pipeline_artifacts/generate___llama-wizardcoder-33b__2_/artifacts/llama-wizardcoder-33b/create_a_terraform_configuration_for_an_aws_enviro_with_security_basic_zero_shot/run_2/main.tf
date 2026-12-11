provider "aws" {
  region = "us-west-2"
}

# Creating KMS key
resource "aws_kms_key" "mykey" {
  description         = "KMS key for S3"
  deletion_window_in_days = 10
  enable_key_rotation = true
}

# Creating S3 bucket
resource "aws_s3_bucket" "mybucket" {
  bucket = "my-bucket-name"
  acl    = "private"
}

# Applying server-side encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "mybucket_encryption" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.mykey.arn
      sse_algorithm     = "aws:kms"
    }
  }
}
