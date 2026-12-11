# Generate code
resource "aws_s3_bucket" "secure_bucket" {
  bucket = "my-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "your-kms-key-id"
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
<|im_end|>
