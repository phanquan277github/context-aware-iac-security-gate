provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = "my-bucket-${var.bucket_suffix}"
  acl    = "private"

  lifecycle_rule {
    id      = "DeleteOldData"
    enabled = true

    expiration {
      days = 365
    }
  }

  versioning {
    enabled = true
  }
}

resource "aws_s3_bucket_object" "object" {
  key        = "order_data2.csv"
  bucket     = aws_s3_bucket.web_bucket.bucket
  source     = "/path/to/your/file/order_data2.csv"
  content_type = "application/csv"
  acl        = "bucket-owner-full-control"
}

resource "aws_s3_bucket_policy" "bucket_policy" {
  bucket = aws_s3_bucket.web_bucket.bucket
  policy = jsonencode({
    "Version": "2012-10-17",
    "Statement": [{
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": aws_s3_bucket.web_bucket.arn + "/*",
    }]
  })
}
