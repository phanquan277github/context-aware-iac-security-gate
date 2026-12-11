terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-west-2" # change as per your requirement
}

variable "bucket_suffix" {
  type        = string
  description = "The suffix to be appended to bucket names"
  default     = "test"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-bucket-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-bucket-${var.bucket_suffix}"

  acl = "private"

  ownership_controls {
    object_ownership = "ObjectWriter"
  }

  public_access_block {
    ignore_public_acls = true
    block_public_acls   = true
    restrict_public_buckets = true
  }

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

resource "aws_s3_bucket_object" "web_data" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "order_data2.csv"  # replace with your local file path
}
