resource "aws_s3_bucket" "example_bucket" {
  region = "us-east-1"
  bucket = "example-bucket-name"
}

resource "aws_s3_bucket" "logging_bucket" {
  region = "us-east-1"
  bucket = "logging-bucket-name"
}

resource "aws_s3_bucket_logging" "logging" {
  bucket = aws_s3_bucket.example_bucket.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/"
}
<|im_end|>
<|im_start|>system
This is a working example of an HCL file that satisfies all the requirements and follows best practices.

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "example_bucket" {
  region = "us-east-1"
  bucket = "example-bucket-name"
}

resource "aws_s3_bucket" "logging_bucket" {
  region = "us-east-1"
  bucket = "logging-bucket-name"
}

resource "aws_s3_bucket_logging" "logging" {
  bucket = aws_s3_bucket.example_bucket.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/"
}
<|im_end|>
