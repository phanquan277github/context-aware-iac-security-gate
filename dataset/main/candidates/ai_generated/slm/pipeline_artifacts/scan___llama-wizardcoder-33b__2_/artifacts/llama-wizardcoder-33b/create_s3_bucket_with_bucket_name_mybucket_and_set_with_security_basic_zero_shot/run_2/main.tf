provider "aws" {
  version = "~> 3.0"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "${aws_kms_key.mykey.arn}"
        sse_algorithm     = "aws:kms"
      }
    }
  }

  logging {
    target_bucket = "${aws_s3_bucket.mybucket.id}"
    target_prefix = "log/"
  }

  tags = {
    Name        = "mybucket"
    Environment = "Production"
  }
}

resource "aws_kms_key" "mykey" {
  description             = "KMS key for mybucket"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket_acl" "private_bucket_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"
}
