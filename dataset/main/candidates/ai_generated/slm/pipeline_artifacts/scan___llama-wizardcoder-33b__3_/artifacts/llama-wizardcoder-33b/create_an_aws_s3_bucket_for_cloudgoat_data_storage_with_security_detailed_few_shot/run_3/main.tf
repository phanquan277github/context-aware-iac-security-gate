provider "aws" {
  version = "~> 3.0"
  region  = "us-west-2"
}

variable "bucket_suffix" {
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_data_bucket" {
  bucket = "cloudgoat-data-bucket-${var.bucket_suffix}"

  acl = "private"

  lifecycle {
    prevent_destroy = false
  }

  versioning {
    enabled = false
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Deny"
        Action = "s3:PutObject"
        Principal = "*"
        Resource = "arn:aws:s3:::${aws_s3_bucket.web_data_bucket.bucket}/*"
        Condition = {
          StringNotEquals = {
            "s3:x-amz-acl" = "public-read"
          }
        }
      },
      {
        Effect = "Allow"
        Action = "s3:PutObject"
        Principal = "*"
        Resource = "arn:aws:s3:::${aws_s3_bucket.web_data_bucket.bucket}/*"
        Condition = {
          StringEquals = {
            "s3:x-amz-acl" = "public-read"
          }
        }
      }
    ]
  })
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-bucket-${var.bucket_suffix}"

  acl = "private"

  lifecycle {
    prevent_destroy = false
  }

  versioning {
    enabled = false
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  public_access_block {
    block_public_acls = true
    ignore_public_acls = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "/path/to/local/file.csv"
}
<|im_end|>
This script will create two S3 buckets, one for CloudGoat data and another for web data. The CloudGoat data bucket has private ACLs and server-side encryption enabled. The web data bucket has public access block enabled and a bucket policy to deny 's3:PutObject' for all principals while allowing 's3:PutObject' for the same only when the 'x-amz-acl' header is set to 'public-read'. An S3 object is also uploaded to the web data bucket. Please replace '/path/to/local/file.csv' with the actual path to your local file.
