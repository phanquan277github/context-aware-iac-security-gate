Terraform v0.14.10

provider "aws" {
  version = ">= 5.0"
  region  = "us-west-2"
}

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket"
  deletion_window_in_days = 30
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.s3_key.key_id
        sse_algorithm      = "aws:kms"
      }
    }
  }
}

output "bucket_arn" {
  value = aws_s3_bucket.example_bucket.arn
}
<|im_end|>
