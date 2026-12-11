# Terraform HCL code
provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "mybucket"
  acl    = "bucket-owner-preferred"

  lifecycle_rule {
    id      = "bucket-lifecycle-rule-1"
    enabled = true

    expiration {
      days = 30
    }
  }
}

resource "aws_s3_bucket_acl" "bucket_acl" {
  bucket = aws_s3_bucket.my_bucket.id
  acl    = "private"
}

<|im_end|>
