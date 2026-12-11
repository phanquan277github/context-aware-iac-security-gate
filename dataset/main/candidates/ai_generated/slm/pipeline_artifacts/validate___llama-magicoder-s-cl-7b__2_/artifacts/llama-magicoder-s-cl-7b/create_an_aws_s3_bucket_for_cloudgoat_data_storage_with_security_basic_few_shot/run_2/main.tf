provider "aws" {
  region = "us-west-2"
}

data "template_file" "bucket_policy" {
  template = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["s3:PutObject"],
      "Resource": "${aws_s3_bucket.web_data_bucket.arn}/*",
      "Principal": "*"
    }
  ]
}
EOF
}

resource "aws_s3_bucket" "data_bucket" {
  bucket = var.bucket_suffix
  acl    = "private"

  lifecycle_rule {
    id      = "cleanup"
    enabled = true

    expiration {
      days = 7
    }
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = var.bucket_suffix
  acl    = "public-read"

  bucket_policy = jsonencode(
    {
      "Version": "2012-10-17",
      "Statement": [
        {
          "Effect": "Allow",
          "Action": ["s3:PutObject"],
          "Resource": "${aws_s3_bucket.web_data_bucket.arn}/*",
          "Principal": "*"
        }
      ]
    }
  )

  lifecycle_rule {
    id      = "cleanup"
    enabled = true

    expiration {
      days = 7
    }
  }
}

resource "aws_s3_bucket_object" "web_data" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "./data/order_data2.csv"
  acl    = "public-read"
}

resource "aws_s3_bucket_public_access_block" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
