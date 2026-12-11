provider "aws" {
  region = "us-west-2"
}

variable "bucket_name" {
  description = "The name of the S3 bucket"
  type        = string
  default     = "test-bucket"
}

variable "kms_key_arn" {
  description = "The ARN of the KMS key for S3 server-side encryption"
  type        = string
  default     = ""
}

resource "aws_s3_bucket" "example" {
  bucket = var.bucket_name
  acl    = "private"
  lifecycle_rule {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example" {
  bucket = aws_s3_bucket.example.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
      kms_master_key_id = var.kms_key_arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "example" {
  bucket = aws_s3_bucket.example.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
