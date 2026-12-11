provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "terraform_key" {
  description         = "KMS key for Terraform"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "terraform_bucket" {
  bucket = "my-terraform-bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_bucket_encryption" {
  bucket = aws_s3_bucket.terraform_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.terraform_key.arn
    }
  }
}
