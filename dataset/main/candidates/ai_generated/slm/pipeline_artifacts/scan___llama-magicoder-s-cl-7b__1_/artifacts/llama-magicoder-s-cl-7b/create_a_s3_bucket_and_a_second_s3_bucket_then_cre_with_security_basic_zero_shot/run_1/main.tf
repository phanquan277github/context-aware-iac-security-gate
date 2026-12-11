# The following code will create two S3 buckets and an S3 bucket logging configuration

# Create S3 Bucket 1
resource "aws_s3_bucket" "bucket1" {
  bucket = "bucket1"
  acl    = "private"
}

# Create S3 Bucket 2
resource "aws_s3_bucket" "bucket2" {
  bucket = "bucket2"
  acl    = "private"
}

# Create S3 Bucket Logging
resource "aws_s3_bucket_logging" "example" {
  bucket = aws_s3_bucket.bucket1.id

  logging {
    target_bucket = aws_s3_bucket.bucket2.id
    target_prefix = "log/"
  }
}
<|im_end|>

This Terraform code will create two S3 buckets and a logging configuration where the logs will be stored in the second bucket and will be prefixed with "log/".
