provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "example" {
  bucket = "example"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example.key_id
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

resource "aws_kms_key" "example" {
  description = "Example KMS key for S3 bucket"
}

output "bucket_arn" {
  value = aws_s3_bucket.example.arn
}

output "kms_key_arn" {
  value = aws_kms_key.example.arn
}
