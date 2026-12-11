# Fenced Code Block
terraform {
  required_version = ">= 0.14"
}

provider "aws" {
  region = "us-west-2"
  # Insert your access credentials here
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "mybucket"
  acl = "private"

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id      = "S3BucketRule"
    enabled = true

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    noncurrent_version_expiration {
      days = 30
    }

    abort_incomplete_multipart_upload_days = 7
  }
}
<|im_end|>
