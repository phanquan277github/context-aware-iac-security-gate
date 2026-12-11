# Terraform version constraint
terraform {
  required_version = ">= 0.14"
}

# AWS provider
provider "aws" {
  region = "us-east-1"
  profile = "myprofile"
}

# Create a new S3 bucket
resource "aws_s3_bucket" "my_bucket" {
  bucket = "mybucket"
  acl    = "private"
  versioning {
    enabled = true
  }
}

# Enable bucket-level lock
resource "aws_s3_bucket_lock_configuration" "my_bucket_lock" {
  bucket_name = aws_s3_bucket.my_bucket.bucket
}
<|im_end|>
