# This is a test bucket
resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
}

# Preventive destruction
resource "aws_s3_bucket_object" "preventive-destruction" {
  bucket = aws_s3_bucket.test-bucket.id
  key    = "preventive_destruction"

  content = "This object is used to prevent the destruction of this bucket"
}

# Public Access Block
resource "aws_s3_bucket_public_access_block" "example" {
  bucket                  = aws_s3_bucket.test-bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "s3_bucket_name" {
  value = aws_s3_bucket.test-bucket.id
}
