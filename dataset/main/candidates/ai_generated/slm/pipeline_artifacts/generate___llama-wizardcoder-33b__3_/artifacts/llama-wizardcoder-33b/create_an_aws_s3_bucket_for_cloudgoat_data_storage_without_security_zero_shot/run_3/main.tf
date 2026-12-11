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
  region = "us-west-2"  ## you should set your desired region here
}

variable "bucket_suffix" {
  type        = string
  description = "A string to append to the end of the bucket name"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
      }
    }
  }

  versioning {
    enabled = true
  }

  ownership_controls {
    rule {
      object_ownership = "ObjectWriter"
    }
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"

  public_access_block {
    block_public_acls       = true
    block_public_policy   = true
    ignore_public_acls    = true
    restrict_public_buckets = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
      }
    }
  }

  versioning {
    enabled = true
  }

  ownership_controls {
    rule {
      object_ownership = "ObjectWriter"
    }
  }
}

resource "aws_s3_bucket_object" "upload_object" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "local/path/to/file/order_data2.csv"  ## replace this with your actual local file path
}

resource "aws_s3_bucket_policy" "allow_put_objects" {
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
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data_bucket.id}/*"
    }
  ]
}
POLICY
}
