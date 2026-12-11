provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "s3_key" {
  description             = "S3 bucket encryption key"
  deletion_window_in_days = 30
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = "${aws_kms_key.s3_key.arn}"
      }
    }
  }
}
