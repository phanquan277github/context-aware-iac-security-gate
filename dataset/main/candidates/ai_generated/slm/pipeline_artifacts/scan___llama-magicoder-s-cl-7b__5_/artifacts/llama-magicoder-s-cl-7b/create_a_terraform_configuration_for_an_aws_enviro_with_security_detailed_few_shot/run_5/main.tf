# Provider Configuration
provider "aws" {
  region = "us-west-2"
}

# KMS Key Configuration
resource "aws_kms_key" "my_key" {
  description             = "My KMS Key"
  deletion_window_in_days = 10
}

# S3 Bucket Configuration
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "${aws_kms_key.my_key.arn}"
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

# Outputs
output "bucket_arn" {
  value = "${aws_s3_bucket.my_bucket.arn}"
}
