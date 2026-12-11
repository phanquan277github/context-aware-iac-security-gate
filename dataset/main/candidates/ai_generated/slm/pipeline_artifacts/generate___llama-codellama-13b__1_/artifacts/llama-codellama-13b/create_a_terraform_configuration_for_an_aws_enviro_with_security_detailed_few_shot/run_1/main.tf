Use the following HCL to generate an AWS environment with a KMS key, S3 bucket, and S3 bucket server-side encryption configuration using the previously defined KMS key and KMS algorithm.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>kms_key
resource "aws_kms_key" "my_kms_key" {
  description             = "My KMS key"
  deletion_window_in_days = 10
}
<|im_end|>
<|im_start|>s3_bucket
resource "aws_s3_bucket" "my_s3_bucket" {
  bucket = "my-s3-bucket"
}
<|im_end|>
<|im_start|>s3_bucket_server_side_encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "my_s3_bucket_server_side_encryption" {
  bucket = aws_s3_bucket.my_s3_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.my_kms_key.arn
    }
  }
}
<|im_end|>
<|im_start|>assistant
Use the following HCL to generate an AWS environment with a KMS key, S3 bucket, and S3 bucket server-side encryption configuration using the previously defined KMS key and KMS algorithm.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
