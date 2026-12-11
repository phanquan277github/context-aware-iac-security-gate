The following code can be used as a starting point:

resource "aws_kms_key" "encryption_key" {
  description         = "The key used for encryption and decryption of objects in the S3 bucket"
  deletion_window_in_days = 30
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "encryption" {
  bucket = aws_s3_bucket.example_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.encryption_key.arn
    }
  }
}

Note that you must replace all placeholder values (such as example-bucket) with valid values for the S3 bucket and KMS key.

Also, you must provide a description for the KMS key as that is a required field.

Note that the KMS key must be deleted after 30 days.
<|im_end|>
