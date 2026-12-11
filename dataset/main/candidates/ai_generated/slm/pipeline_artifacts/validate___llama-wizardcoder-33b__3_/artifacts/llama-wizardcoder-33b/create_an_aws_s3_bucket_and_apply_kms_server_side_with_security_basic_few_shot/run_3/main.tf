# Provider configuration
provider "aws" {
  region = "us-west-2"
}

# Variables
variable "bucket_name" {
  type    = string
  default = "my-secure-bucket"
}

variable "kms_key_arn" {
  type    = string
  default = "arn:aws:kms:us-west-2:123456789012:key/1234abcd-12ab-34cd-56ef-1234567890123"
}

# S3 Bucket resource
resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name
}

# S3 Bucket server-side encryption resource
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
  }
}
