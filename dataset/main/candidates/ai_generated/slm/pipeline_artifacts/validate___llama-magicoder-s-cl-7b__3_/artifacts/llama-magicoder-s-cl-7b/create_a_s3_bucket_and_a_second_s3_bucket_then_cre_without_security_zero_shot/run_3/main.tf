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

variable "bucket_name" {
  type        = string
  description = "The name of the bucket to create"
}

resource "aws_s3_bucket" "example_bucket_1" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket" "example_bucket_2" {
  bucket = "my-logs-bucket"
}

resource "aws_s3_bucket_logging" "example_logging" {
  bucket = aws_s3_bucket.example_bucket_1.id

  target_bucket = aws_s3_bucket.example_bucket_2.id
  target_prefix = "log/"
}

output "bucket_1_id" {
  value = aws_s3_bucket.example_bucket_1.id
}

output "bucket_2_id" {
  value = aws_s3_bucket.example_bucket_2.id
}

output "logging_status" {
  value = aws_s3_bucket_logging.example_logging.target_bucket
}
