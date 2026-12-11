resource "aws_s3_bucket" "example_bucket" {
  bucket = "example_bucket"
}

resource "aws_s3_bucket_logging" "example_bucket_logging" {
  bucket              = aws_s3_bucket.example_bucket.id
  target_bucket       = "example_bucket_logs"
  target_prefix       = "log/"
  target_grant        = {
    type        = "AmazonS3BucketGrant"
    permissions = ["FULL_CONTROL"]
  }
}
