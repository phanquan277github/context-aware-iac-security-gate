provider "aws" {
  region = "us-west-2"
}

variable "bucket_name" {
  description = "The name of the S3 bucket"
  type        = string
}

variable "kms_key_arn" {
  description = "The ARN of the KMS key for server-side encryption"
  type        = string
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored"
  type        = string
}

resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
