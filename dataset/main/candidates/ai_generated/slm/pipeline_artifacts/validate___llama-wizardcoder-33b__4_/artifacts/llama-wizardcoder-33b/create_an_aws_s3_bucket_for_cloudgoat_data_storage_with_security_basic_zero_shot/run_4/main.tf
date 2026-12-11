provider "aws" {
  region = "us-west-2"
  version = "~> 3.0"
}

variable "bucket_suffix" {
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl = "private"
  object_ownership_controls {
    object_writer = "ObjectWriter"
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}"
  acl = "private"
  public_access_block {
    ignore_public_acls = true
    block_public_acls = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key = "order_data2.csv"
  source = "/path/to/local/file/order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Stmt",
      "Action": [
        "s3:PutObject"
      ],
      "Effect": "Allow",
      "Resource": "${aws_s3_bucket.web_data.arn}/*",
      "Principal": "*"
    }
  ]
}
POLICY
}
