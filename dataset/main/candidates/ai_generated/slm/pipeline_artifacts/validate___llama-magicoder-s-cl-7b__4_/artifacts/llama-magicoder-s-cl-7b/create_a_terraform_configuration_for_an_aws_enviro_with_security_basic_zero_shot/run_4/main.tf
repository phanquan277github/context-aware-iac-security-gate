# Define the KMS key with a specified description and a set deletion window in days
resource "aws_kms_key" "my_key" {
  description             = "My key"
  deletion_window_in_days = 10
}

# Define the S3 bucket
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
  # ... other configuration
}

# Enable server-side encryption for the S3 bucket using the previously defined KMS key
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "${aws_kms_key.my_key.arn}"
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
<|im_end|>
