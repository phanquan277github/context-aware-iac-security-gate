provider "aws" {
  version = ">= 5.0"
  region  = "us-east-1"
}

variable "bucket_name" {
  type        = string
  description = "The name of the S3 bucket"
  default     = "mybucket"
}

resource "aws_s3_bucket" "example" {
  bucket = var.bucket_name
  acl    = "bucket-owner-preferred"
}

resource "aws_s3_bucket_acl" "example" {
  bucket = aws_s3_bucket.example.id
  acl    = "private"
}

output "bucket_name" {
  value = aws_s3_bucket.example.bucket
}

output "bucket_acl" {
  value = aws_s3_bucket_acl.example.acl
}<|im_end|>
