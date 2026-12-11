# S3 bucket creation
resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-bucket"
  acl    = "log-delivery-write"
  versioning {
    enabled = true
  }
}

# Another S3 bucket creation
resource "aws_s3_bucket" "log_bucket" {
  bucket = "log-bucket"
  acl    = "private"
}

# S3 logging resource
resource "aws_s3_bucket_logging" "example_logging" {
  bucket = aws_s3_bucket.example_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}
<|im_end|>
