provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "example_bucket1" {
  bucket = "my-example-bucket1"
}

resource "aws_s3_bucket" "example_bucket2" {
  bucket = "my-example-bucket2"
}

resource "aws_s3_bucket_logging" "example_bucket1_logging" {
  bucket = aws_s3_bucket.example_bucket1.id
  
  target_bucket = aws_s3_bucket.example_bucket2.id
  target_prefix = "log/"
}
