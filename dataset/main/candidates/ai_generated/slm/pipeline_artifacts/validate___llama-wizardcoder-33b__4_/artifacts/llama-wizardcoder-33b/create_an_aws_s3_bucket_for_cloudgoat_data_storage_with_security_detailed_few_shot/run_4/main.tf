variable "bucket_suffix" {
  type = string
  default = "test"
}

provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "object_writer_bucket" {
  bucket = "object-writer-bucket-${var.bucket_suffix}"

  acl    = "private"
  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowObjectWriter",
      "Effect": "Allow",
      "Principal": {
        "AWS": "*"
      },
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data_bucket.id}/*"
    }
  ]
}
POLICY
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-bucket-${var.bucket_suffix}"

  acl    = "private"

  public_access_block {
    ignore_public_acls = true
    block_public_acls   = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "./path/to/local/file"
}
