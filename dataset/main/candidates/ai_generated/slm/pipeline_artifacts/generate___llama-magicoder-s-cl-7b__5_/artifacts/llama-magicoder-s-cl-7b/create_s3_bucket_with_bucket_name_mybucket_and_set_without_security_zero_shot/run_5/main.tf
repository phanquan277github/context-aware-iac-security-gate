# Required provider version
terraform {
  required_providers {
    aws = {
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-west-2"
}

variable "bucket_name" {
  type        = string
  description = "Name of the S3 Bucket"
}

resource "aws_s3_bucket" "bucket" {
  bucket        = var.bucket_name
  acl           = "bucket-owner-preferred"
  force_destroy = true
}

resource "aws_s3_bucket_acl" "private" {
  bucket = aws_s3_bucket.bucket.id
  acl    = "private"
}
