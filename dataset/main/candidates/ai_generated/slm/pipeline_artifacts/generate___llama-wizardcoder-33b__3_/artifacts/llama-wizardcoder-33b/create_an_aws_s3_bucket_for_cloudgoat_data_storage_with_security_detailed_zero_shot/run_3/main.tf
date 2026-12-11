provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  type    = string
  default = "test"
}

resource "aws_s3_bucket" "bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  ownership_controls {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"

  versioning {
    enabled = true
  }

  policy = <<POLICY
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "AllowPublicRead",
            "Effect": "Allow",
            "Principal": "*",
            "Action": "s3:GetObject",
            "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data_bucket.id}/*"
        }
    ]
}
POLICY

  public_access_block {
    block_public_acls       = true
    block_public_policy    = true
    ignore_public_acls     = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_object" "object" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "local_file_path/order_data2.csv"

  acl = "public-read"
}
