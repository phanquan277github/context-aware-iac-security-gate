provider "aws" {
  region     = "us-west-2"
  access_key = "your-access-key"
  secret_key = "your-secret-key"
}

resource "aws_kms_key" "mykey" {
  description = "KMS key"
  deletion_window_in_days = 10
  enable_key_rotation = true
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "my-s3-bucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.mykey.arn
        s3_bucket_name = aws_s3_bucket.mybucket.id
      }
    }
  }

  tags = {
    Environment = "Dev"
    Name        = "My S3 bucket"
  }
}
