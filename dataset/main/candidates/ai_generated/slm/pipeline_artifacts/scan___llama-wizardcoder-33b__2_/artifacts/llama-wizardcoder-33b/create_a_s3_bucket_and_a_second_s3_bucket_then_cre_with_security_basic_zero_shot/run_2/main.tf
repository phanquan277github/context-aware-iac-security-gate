provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-bucket"
  acl = "private"
  versioning {
    enabled = true
  }
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "${aws_kms_key.log.arn}"
        sse_algorithm = "aws:kms"
      }
    }
  }
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "log-bucket"
  acl = "private"
  versioning {
    enabled = true
  }
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "${aws_kms_key.log.arn}"
        sse_algorithm = "aws:kms"
      }
    }
  }
}

resource "aws_s3_bucket_logging" "example_log" {
  bucket = aws_s3_bucket.example_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

resource "aws_kms_key" "log" {
  description = "KMS key for logging"
  deletion_window_in_days = 7
  enable_key_rotation = true
}
