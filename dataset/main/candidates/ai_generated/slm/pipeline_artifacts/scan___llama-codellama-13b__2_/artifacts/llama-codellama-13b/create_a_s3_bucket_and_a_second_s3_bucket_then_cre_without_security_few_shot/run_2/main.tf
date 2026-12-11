provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-bucket"

  tags = {
    Name        = "Example Bucket"
    Environment = "Dev"
  }
}

resource "aws_s3_bucket" "example_bucket_2" {
  bucket = "example-bucket-2"

  tags = {
    Name        = "Example Bucket 2"
    Environment = "Dev"
  }
}

resource "aws_s3_bucket_logging" "example_bucket_logging" {
  bucket = aws_s3_bucket.example_bucket.id

  target_bucket = aws_s3_bucket.example_bucket_2.id
  target_prefix = "log/"
}

output "example_bucket_id" {
  value = aws_s3_bucket.example_bucket.id
}

output "example_bucket_2_id" {
  value = aws_s3_bucket.example_bucket_2.id
}

output "example_bucket_logging_target_bucket" {
  value = aws_s3_bucket_logging.example_bucket_logging.target_bucket
}

output "example_bucket_logging_target_prefix" {
  value = aws_s3_bucket_logging.example_bucket_logging.target_prefix
}
