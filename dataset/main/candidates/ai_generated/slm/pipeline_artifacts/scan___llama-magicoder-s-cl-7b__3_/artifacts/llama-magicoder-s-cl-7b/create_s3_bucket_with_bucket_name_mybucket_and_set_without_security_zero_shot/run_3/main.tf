provider "aws" {
  version = ">= 5.0"
}

variable "region" {
  description = "The AWS region for the S3 bucket."
  type        = string
  default     = "us-west-2"
}

variable "bucket_name" {
  description = "The name of the S3 bucket to create."
  type        = string
  default     = "mybucket"
}

resource "aws_s3_bucket" "bucket" {
  bucket        = var.bucket_name
  region        = var.region
  acl           = "bucket-owner-preferred"
  force_destroy = true
}

resource "aws_s3_bucket_acl" "bucket_acl" {
  bucket = aws_s3_bucket.bucket.id
  acl    = "private"
}
