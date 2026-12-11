variable "bucket_suffix" {
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  policy = <<POLICY
{
  "Id": "Policy16459296600360",
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Stmt16459296565597",
      "Action": [
        "s3:PutObject"
      ],
      "Effect": "Allow",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data.id}/*",
      "Principal": "*"
    }
  ]
}
POLICY
}

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  policy = "public-read"

  public_access_block {
    ignore_public_acls = true
    block_public_acls = true
    block_public_policy = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
}

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = "local_file_path"
}
