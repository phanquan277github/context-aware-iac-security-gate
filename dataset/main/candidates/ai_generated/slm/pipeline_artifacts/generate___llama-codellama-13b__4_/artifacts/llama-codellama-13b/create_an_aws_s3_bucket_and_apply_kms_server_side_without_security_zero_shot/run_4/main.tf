---

provider "aws" {
  region = var.aws_region
}

resource "aws_kms_key" "this" {
  description = "kms key for s3 bucket"
}

resource "aws_s3_bucket" "this" {
  bucket        = var.bucket_name
  force_destroy = true
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = aws_kms_key.this.arn
      }
    }
  }
}

output "s3_bucket_id" {
  value = aws_s3_bucket.this.id
}

output "s3_bucket_arn" {
  value = aws_s3_bucket.this.arn
}

output "kms_key_arn" {
  value = aws_kms_key.this.arn
}

output "kms_key_id" {
  value = aws_kms_key.this.id
}

variable "aws_region" {
  type        = string
  description = "AWS region for the infrastructure"
}

variable "bucket_name" {
  type        = string
  description = "bucket name for the infrastructure"
}

variable "kms_key_alias" {
  type        = string
  description = "kms key alias for the infrastructure"
}
<|im_end|>
