# Configure the AWS Provider
provider "aws" {
  region = "us-east-1"
}

# Create AWS KMS Key
resource "aws_kms_key" "mykey" {
  description = "This key is used to encrypt bucket objects"
}

# Create S3 bucket with server side encryption using AWS KMS
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.mykey.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
