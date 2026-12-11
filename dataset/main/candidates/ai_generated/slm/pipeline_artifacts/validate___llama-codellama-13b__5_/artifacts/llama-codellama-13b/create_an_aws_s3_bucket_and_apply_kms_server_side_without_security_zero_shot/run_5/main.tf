---

resource "aws_s3_bucket" "example" {
  bucket = "example-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

resource "aws_kms_key" "example" {
  description = "This key is used to encrypt s3 buckets"
}
<|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end|>

<|im_start|>im_code|/|im_end
