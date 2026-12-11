Please provide more information on what you need help with.
<|im_end|>
<|im_start|>system
Here you go:

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "bucket1" {
  bucket = "mybucket1"
}

resource "aws_s3_bucket" "bucket2" {
  bucket = "mybucket2"
}

resource "aws_s3_bucket_policy" "bucket1" {
  bucket = aws_s3_bucket.bucket1.id
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "delivery.logs.amazonaws.com"
      },
      "Action": "s3:PutObject",
      "Resource": [
        "arn:aws:s3:::mybucket2/*"
      ]
    }
  ]
}
EOF
}

resource "aws_s3_bucket_policy" "bucket2" {
  bucket = aws_s3_bucket.bucket2.id
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "delivery.logs.amazonaws.com"
      },
      "Action": "s3:PutObject",
      "Resource": [
        "arn:aws:s3:::mybucket2/*"
      ]
    }
  ]
}
EOF
}

resource "aws_s3_bucket_logging" "bucket1" {
  bucket        = aws_s3_bucket.bucket1.id
  target_bucket = aws_s3_bucket.bucket2.id
  target_prefix = "log/"
}

output "bucket1_id" {
  value = aws_s3_bucket.bucket1.id
}

output "bucket2_id" {
  value = aws_s3_bucket.bucket2.id
}
<|im_end|>
