Generating Terraform code for AWS S3 bucket with KMS server side encryption using a pre-existing KMS key resource...

**KMS Key Resource:**
resource "aws_kms_key" "this" {
  description = "Example KMS Key for S3 bucket server side encryption"
}

**S3 Bucket Resource:**
resource "aws_s3_bucket" "this" {
  bucket = "example-s3-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = aws_kms_key.this.arn
      }
    }
  }
}

**Outputs:**
output "kms_key_arn" {
  value = aws_kms_key.this.arn
}

output "s3_bucket_arn" {
  value = aws_s3_bucket.this.arn
}

<|im_end|>
