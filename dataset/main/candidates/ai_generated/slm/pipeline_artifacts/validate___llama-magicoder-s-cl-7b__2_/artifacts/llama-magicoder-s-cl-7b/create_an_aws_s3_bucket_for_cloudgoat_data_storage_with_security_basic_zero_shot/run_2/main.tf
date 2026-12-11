provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "bucket-1" {
  bucket = "bucket-1-${var.bucket_suffix}"
  acl    = "public-read"
}

resource "aws_s3_bucket" "bucket-2" {
  bucket = "bucket-2-${var.bucket_suffix}"
}

resource "aws_s3_bucket_object" "object" {
  bucket = aws_s3_bucket.bucket-2.id
  key    = "order_data2.csv"
  source = "./order_data2.csv"
}

resource "aws_s3_bucket_public_access_block" "bucket-2" {
  bucket = aws_s3_bucket.bucket-2.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "bucket-2" {
  bucket = aws_s3_bucket.bucket-2.id
  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": "*",
    "Action": "s3:PutObject",
    "Resource": "arn:aws:s3:::${aws_s3_bucket.bucket-2.id}/*"
  }]
}
POLICY
}
