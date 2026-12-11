variable "bucket_suffix" {
  default = "test"
}

provider "aws" {
  region = "us-west-2"
}

resource "random_string" "bucket_suffix" {
  length = 10
  special = false
  upper = false
}

resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "cloudgoat-data-storage-${var.bucket_suffix}-${random_string.bucket_suffix.result}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  object_ownership_controls {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-storage-${var.bucket_suffix}-${random_string.bucket_suffix.result}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  public_access_block {
    ignore_public_acls = true
    block_public_acls = true
    restrict_public_buckets = true
  }

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadGetObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data_storage.bucket}/*"
    }
  ]
}
POLICY

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web_data_storage.id
  key    = "order_data2.csv"
  source = "local/path/order_data2.csv"
}
