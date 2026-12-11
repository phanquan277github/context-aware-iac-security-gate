variable "bucket_suffix" {
  type = string
}

variable "internal_cidr" {
  type = string
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-${var.bucket_suffix}"
  acl    = "private"
}

resource "aws_s3_bucket_acl" "cloudgoat_bucket" {
  bucket = aws_s3_bucket.cloudgoat_bucket.id
  acl    = "private"

  access_control_policy {
    grant {
      grantee {
        type = "Group"
        uri  = "http://acs.amazonaws.com/groups/s3/LogDelivery"
      }
      permission = "FullControl"
    }

    grant {
      grantee {
        type = "Group"
        uri  = "http://acs.amazonaws.com/groups/s3/ObjectWriter"
      }
      permission = "FullControl"
    }
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"
}

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "order_data2.csv"
  acl    = "private"
}

resource "aws_s3_bucket_public_access_block" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  ignore_public_acls = true
  block_public_acls   = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowPutObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "${aws_s3_bucket.web_data_bucket.arn}/*"
    }
  ]
}
POLICY
}
