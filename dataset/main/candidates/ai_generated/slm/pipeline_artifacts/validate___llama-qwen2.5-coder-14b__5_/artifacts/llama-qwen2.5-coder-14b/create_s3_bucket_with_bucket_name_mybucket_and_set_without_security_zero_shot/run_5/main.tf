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
  region = "us-west-2"  # Set your desired AWS region
}

variable "bucket_name" {
  description = "The name of the S3 bucket"
  type        = string
  default     = "mybucket"
}

resource "aws_s3_bucket" "this" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_ownership_controls" "bucket_owner" {
  bucket = aws_s3_bucket.this.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "bucket_private" {
  bucket = aws_s3_bucket_ownership_controls.bucket_owner.bucket
  acl    = "private"
  depends_on = [aws_s3_bucket_ownership_controls.bucket_owner]
}
