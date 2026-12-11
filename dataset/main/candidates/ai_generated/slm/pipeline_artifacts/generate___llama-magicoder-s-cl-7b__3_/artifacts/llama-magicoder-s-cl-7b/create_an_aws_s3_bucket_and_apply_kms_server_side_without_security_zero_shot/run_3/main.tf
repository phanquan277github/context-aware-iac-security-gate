resource "aws_s3_bucket" "example_bucket" {
  bucket        = var.bucket_name
  acl           = "private"
  region        = var.aws_region
  force_destroy = true

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = var.kms_key_id
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

resource "aws_kms_key" "example_key" {
  description = "This key is used to encrypt some stuff"
}
