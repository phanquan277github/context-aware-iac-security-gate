provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "cloudgoat" {
  bucket = "cloudgoat${var.bucket_suffix}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  lifecycle_rule {
    id      = "lifecycle"
    enabled = true

    expiration {
      days = 30
    }
  }
}

resource "aws_s3_bucket" "web" {
  bucket = "web${var.bucket_suffix}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id      = "lifecycle"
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
      "Sid": "PublicAccessBlock",
      "Effect": "Deny",
      "Principal": "*",
      "Action": [
        "s3:PutObject",
        "s3:GetObject"
      ],
      "Resource": "arn:aws:s3:::web${var.bucket_suffix}/*"
    }
  ]
}
POLICY
}

resource "aws_s3_bucket_object" "order_data2" {
  bucket = aws_s3_bucket.web.bucket
  key    = "order_data2.csv"
  source = "path/to/order_data2.csv"
}
