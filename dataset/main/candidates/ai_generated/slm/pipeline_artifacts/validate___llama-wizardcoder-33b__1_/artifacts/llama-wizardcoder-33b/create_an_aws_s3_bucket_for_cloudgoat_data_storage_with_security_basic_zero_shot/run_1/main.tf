provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"
}

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}"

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
    block_public_acls  = true
  }

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowPutObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data.id}/*"
    }
  ]
}
POLICY
}

resource "aws_s3_bucket_object" "upload_file" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = "local_file_path"
}
