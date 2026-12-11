AWS S3 bucket with encryption using KMS.

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.my_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

resource "aws_kms_key" "my_key" {
  description = "My key"
}
<|im_end|>

Please note that the actual code may vary depending on your specific needs and the specific resources you're trying to create. The provided examples only demonstrate a simple setup for a S3 bucket and a KMS key.
