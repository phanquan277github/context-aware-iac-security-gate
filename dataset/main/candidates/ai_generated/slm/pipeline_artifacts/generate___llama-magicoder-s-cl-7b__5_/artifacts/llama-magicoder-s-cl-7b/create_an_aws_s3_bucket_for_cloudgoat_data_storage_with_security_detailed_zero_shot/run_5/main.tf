provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "data_bucket" {
  bucket = "my-bucket-test"
  acl = "private"

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id      = "data"
    enabled = true

    noncurrent_version_expiration {
      days = 30
    }
  }
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = "my-bucket-web"
  acl = "public-read"

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id      = "web"
    enabled = true

    noncurrent_version_expiration {
      days = 30
    }
  }

  bucket_policy = <<POLICY
  {
    "Version": "2012-10-17",
    "Statement": [
      {
        "Sid": "PublicReadGetObject",
        "Effect": "Allow",
        "Principal": "*",
        "Action": ["s3:GetObject"],
        "Resource": ["arn:aws:s3:::my-bucket-web/*"]
      }
    ]
  }
  POLICY
}
