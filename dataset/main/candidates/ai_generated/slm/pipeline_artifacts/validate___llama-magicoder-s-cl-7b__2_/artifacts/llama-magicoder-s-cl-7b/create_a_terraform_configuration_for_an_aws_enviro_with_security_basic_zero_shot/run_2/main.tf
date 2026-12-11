resource "aws_kms_key" "example" {
  description = "Terraform managed KMS key"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "example" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example.key_id
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
