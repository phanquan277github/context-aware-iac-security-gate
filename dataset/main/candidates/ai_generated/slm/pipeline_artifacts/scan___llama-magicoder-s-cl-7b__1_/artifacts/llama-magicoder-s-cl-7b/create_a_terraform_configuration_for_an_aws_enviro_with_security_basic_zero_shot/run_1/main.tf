# This configuration defines an AWS KMS Key with a specific description and deletion window.
resource "aws_kms_key" "example" {
  description             = "This key is used to encrypt some important resources in my project"
  deletion_window_in_days = 30
}

# This configuration defines an S3 bucket with a specified name.
resource "aws_s3_bucket" "example" {
  bucket = "my-bucket"
}

# This configuration configures server-side encryption for the S3 bucket.
resource "aws_s3_bucket_server_side_encryption" "example" {
  bucket = aws_s3_bucket.example.id
  
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.example.arn
    }
  }
}
<|im_end|>
