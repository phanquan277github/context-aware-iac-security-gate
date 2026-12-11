# Define provider
provider "aws" {
  region  = "us-west-2"
  version = "~> 5.0"
}

# Define S3 bucket
resource "aws_s3_bucket" "bucket" {
  bucket = "my-bucket"
  acl    = "private"

  versioning {
    enabled = true
  }
}

# Define second S3 bucket
resource "aws_s3_bucket" "bucket2" {
  bucket = "my-bucket2"
  acl    = "private"
}

# Define logging resource for the first bucket
resource "aws_s3_bucket_logging" "logging" {
  bucket = aws_s3_bucket.bucket.id

  target_bucket = aws_s3_bucket.bucket2.id
  target_prefix = "log/"
}
<|im_end|>
