provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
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

  lifecycle {
    prevent_destroy = false
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}"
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

  lifecycle {
    prevent_destroy = false
  }

  public_access_block {
    ignore_public_acls = true
    block_public_acls  = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_policy" "web_data_put_objects" {
  bucket = aws_s3_bucket.web_data.id
  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data.bucket}/*"
    }
  ]
}
POLICY
}

resource "aws_s3_object" "upload_order_data" {
  bucket       = aws_s3_bucket.web_data.id
  key          = "order_data2.csv"
  source       = "./order_data2.csv"
  etag         = filemd5("./order_data2.csv")
  content_type = "text/csv"
}
