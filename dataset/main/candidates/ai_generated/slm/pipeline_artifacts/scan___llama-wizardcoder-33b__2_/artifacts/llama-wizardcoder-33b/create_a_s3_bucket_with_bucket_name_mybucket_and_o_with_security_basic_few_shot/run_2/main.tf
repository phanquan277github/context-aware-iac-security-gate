# Provider configuration
provider "aws" {
  region  = "us-west-2"
}

# S3 bucket resource
resource "aws_s3_bucket" "my_bucket" {
  bucket = "mybucket"
}

# S3 bucket versioning resource
resource "aws_s3_bucket_versioning" "versioning" {
  bucket = aws_s3_bucket.my_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# S3 bucket object lock configuration resource
resource "aws_s3_bucket_object_lock_configuration" "object_lock" {
  bucket = aws_s3_bucket.my_bucket.id
  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 5
    }
  }
}
