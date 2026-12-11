This code meets your requirements:

provider "aws" {
  region = "us-east-1"
}

variable "bucket_suffix" {
  type        = string
  description = "Bucket suffix for CloudGoat data storage"
  default     = "test"
}

resource "aws_s3_bucket" "data_bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  grant {
    id          = "ObjectWriter"
    permissions = ["FULL_CONTROL"]
    type        = "CanonicalUser"
  }
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = "cloudgoat-web-${var.bucket_suffix}"
  acl    = "private"

  public_access_block {
    ignore_public_acls      = true
    block_public_acls       = true
    block_public_policy     = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_object" "file_upload" {
  bucket = aws_s3_bucket.web_bucket.id
  key    = "order_data2.csv"
  source = "/home/ubuntu/order_data2.csv"
}

resource "aws_s3_bucket_policy" "file_upload_policy" {
  bucket = aws_s3_bucket.web_bucket.id

  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Allow PutObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_bucket.id}/*"
    }
  ]
}
EOF
}
<|im_end|>
