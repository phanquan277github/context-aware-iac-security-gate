provider "aws" {
  region = "us-west-2"  # Specify your desired AWS region
}

# Define a KMS key with a specific description and a set deletion window in days
resource "aws_kms_key" "my_kms_key" {
  description             = "My custom KMS key for S3 bucket encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true
}

# Define an S3 bucket with a specified name
resource "aws_s3_bucket" "my_s3_bucket" {
  bucket = "my-unique-s3-bucket-name"
  acl    = "private"  # Ensure the bucket is not publicly accessible

  # Enable versioning
  versioning {
    enabled = true
  }

  # Enable logging to a separate S3 bucket (ensure this bucket exists)
  logging {
    target_bucket = "my-s3-bucket-logs"
    target_prefix = "log/"
  }
}

# Configure server-side encryption for the S3 bucket using the previously defined KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "my_s3_bucket_encryption" {
  bucket = aws_s3_bucket.my_s3_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.my_kms_key.arn
    }
  }
}
