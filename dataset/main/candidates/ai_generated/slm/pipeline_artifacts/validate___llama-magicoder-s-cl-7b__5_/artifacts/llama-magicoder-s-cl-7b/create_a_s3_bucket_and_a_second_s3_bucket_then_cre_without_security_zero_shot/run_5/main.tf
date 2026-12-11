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
  region = "us-west-2"
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "my-bucket"
}

resource "aws_s3_bucket" "example_bucket_log" {
  bucket = "my-bucket-log"
}

resource "aws_s3_bucket_logging" "example" {
  bucket = aws_s3_bucket.example_bucket.id
  target_bucket = aws_s3_bucket.example_bucket_log.id
  target_prefix = "log/"
}
