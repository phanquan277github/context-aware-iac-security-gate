terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-west-2"  # Change this to your preferred region
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "my-example-bucket"  # Change this to your bucket name
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-example-log-bucket"  # Change this to your log bucket name
}

resource "aws_s3_bucket_logging" "log" {
  bucket = aws_s3_bucket.example_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}
