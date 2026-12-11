provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Unique name for the S3 bucket. Must be globally unique."
  type        = string
  default     = "test-bucket"
}

# --- Main S3 Bucket ---

resource "aws_s3_bucket" "secure_bucket" {
  # Note: Bucket names must be globally unique. The default 'test-bucket' will likely need to be changed.
  bucket = var.bucket_name
}

# Control: Set bucket ACL to private
resource "aws_s3_bucket_acl" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  acl    = "private"
}

# Control: Prevent accidental deletion or data loss by enabling versioning
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Control: Block all public access at the bucket level
resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Control: Enforce encryption at rest using AES256
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}
