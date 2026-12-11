Terraform v0.14.11
+ provider.aws v3.65.0

resource "aws_s3_bucket" "cloud_goat_bucket" {
  bucket = "cloud-goat-data-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id      = "object_writer_access"
    enabled = true

    noncurrent_version_expiration {
      days = 30
    }

    abort_incomplete_multipart_upload_days = 30
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"

  public_access_block {
    ignore_public_acls       = true
    block_public_acls        = true
    block_public_policy      = true
    restrict_public_buckets  = true
  }
}

resource "aws_s3_bucket_object" "web_data_object" {
  bucket = aws_s3_bucket.web_data_bucket.bucket
  key    = "order_data2.csv"
  source = "./order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.bucket
  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data_bucket.bucket}/*"
    }
  ]
}
POLICY
}
<|im_end|>
```
