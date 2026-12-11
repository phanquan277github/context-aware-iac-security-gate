provider "aws" {
  version = "~> 3.0"
  region  = "us-west-2"
}

variable "bucket_suffix" {
  type = string
  default = "test"
}

resource "aws_s3_bucket" "data_storage" {
  bucket = "data-storage-${var.bucket_suffix}"
  acl    = "private"
  versioning {
    enabled = true
  }
}

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-storage-${var.bucket_suffix}"
  acl    = "private"
  versioning {
    enabled = true
  }

  website {
    index_document = "index.html"
    error_document = "error.html"
  }

  public_access_block {
    ignore_public_acls = true
    block_public_acls  = true
    block_public_policy = true
  }
}

resource "aws_s3_bucket_policy" "allow_put_object" {
  bucket = aws_s3_bucket.web_data_storage.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowPutObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.web_data_storage.arn}/*"
      },
    ]
  })
}

resource "aws_s3_bucket_object" "upload_data" {
  bucket = aws_s3_bucket.web_data_storage.id
  key    = "order_data2.csv"
  source = "local/path/to/order_data2.csv"
}
