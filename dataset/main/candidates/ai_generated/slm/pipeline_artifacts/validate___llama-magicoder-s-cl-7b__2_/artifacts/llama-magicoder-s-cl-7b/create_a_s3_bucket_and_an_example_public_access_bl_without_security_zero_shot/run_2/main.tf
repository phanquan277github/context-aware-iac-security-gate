provider "aws" {
  version = ">= 5.0"
  region  = "us-west-2"
}

terraform {
  required_providers {
    aws = ">= 5.0"
  }
  required_version = ">= 1.5.0"
}

variable "bucket_name" {
  description = "Name for the S3 bucket"
  type        = string
}

variable "public_access_block" {
  description = "Enable public access block on the bucket"
  type        = bool
}

resource "aws_s3_bucket" "example" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_public_access_block" "example" {
  bucket     = aws_s3_bucket.example.id
  enabled    = var.public_access_block
  depends_on = [aws_s3_bucket.example]
}

output "bucket_name" {
  value = aws_s3_bucket.example.id
}

output "public_access_block" {
  value = var.public_access_block
}
