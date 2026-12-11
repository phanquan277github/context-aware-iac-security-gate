provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  lifecycle_rule {
    id      = "protect-data"
    enabled = true

    noncurrent_version_expiration {
      days = 30
    }
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "cloudgoat-web-data-${var.bucket_suffix}"
  acl    = "public"

  policy = jsonencode({
    "Version": "2012-10-17",
    "Statement": [
      {
        "Sid": "AllowPutObject",
        "Effect": "Allow",
        "Principal": "*",
        "Action": ["s3:PutObject"],
        "Resource": ["arn:aws:s3:::${var.bucket_suffix}-web-data/*"]
      }
    ]
  })

  public_access_block {
    ignore_public_acls       = true
    block_public_acls        = true
    block_public_policy      = true
  }
}

resource "aws_s3_bucket_object" "data_order" {
  bucket  = aws_s3_bucket.cloudgoat_data.id
  key     = "order_data2.csv"
  source  = "data/order_data2.csv"
}
