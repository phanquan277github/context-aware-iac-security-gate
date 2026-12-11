<|im_end|>
<|im_start|>user
provider "aws" {
  region = "us-east-1"
}

resource "aws_kms_key" "example" {
  description = "Example KMS key"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "example" {
  bucket = "example-bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example" {
  bucket = aws_s3_bucket.example.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.example.arn
      sse_algorithm = "aws:kms"
    }
  }
}

<|im_end|>
<|im_start|>assistant
<|im_end|>
