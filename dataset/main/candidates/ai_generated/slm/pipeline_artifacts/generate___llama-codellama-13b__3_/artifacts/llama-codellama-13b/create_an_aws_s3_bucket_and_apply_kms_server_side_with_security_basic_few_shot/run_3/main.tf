resource "aws_s3_bucket" "secure_bucket" {
  bucket = "my-secure-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.my_kms_key.id
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

resource "aws_kms_key" "my_kms_key" {
  description             = "KMS key for secure bucket"
  deletion_window_in_days = 10
}
