# Create a S3 bucket
resource "aws_s3_bucket" "my-bucket" {
  bucket = "my-bucket"
  acl    = "public-read"
}

# Create a second S3 bucket
resource "aws_s3_bucket" "logging-bucket" {
  bucket = "logging-bucket"
  acl    = "log-delivery-write"
}

# Create a logging resource for the first S3 bucket
resource "aws_s3_bucket_logging" "logging" {
  bucket = aws_s3_bucket.my-bucket.id

  target_bucket = aws_s3_bucket.logging-bucket.id
  target_prefix = "log/"
}

output "bucket_arn" {
  value = aws_s3_bucket.my-bucket.arn
}
<|im_end|>

The assistant code creates a S3 bucket, a second S3 bucket for logging, and a logging resource for the first bucket that stores logs in the second bucket with a prefix of "log/". The Terraform HCL code is properly formatted and follows Terraform and AWS provider conventions.
