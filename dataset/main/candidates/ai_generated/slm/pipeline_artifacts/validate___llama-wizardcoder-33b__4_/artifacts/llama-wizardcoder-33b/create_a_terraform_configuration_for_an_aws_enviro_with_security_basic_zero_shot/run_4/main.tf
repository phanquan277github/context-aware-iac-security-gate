provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "terraform_demo" {
  description             = "KMS key for Terraform Demo"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "terraform_demo" {
  bucket = "terraform-demo-bucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.terraform_demo.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
