### S3 Bucket for CloudGoat Data

resource "aws_s3_bucket" "cloudgoat_data_bucket" {
  bucket = "cloudgoat-data-bucket-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  lifecycle_rule {
    id      = "expiration"
    enabled = true

    expiration {
      days = 30
    }
  }
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_bucket" {
  bucket = aws_s3_bucket.cloudgoat_data_bucket.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

### S3 Bucket for Web Data

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-bucket-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  lifecycle_rule {
    id      = "expiration"
    enabled = true

    expiration {
      days = 30
    }
  }
}

### S3 Bucket Policy for Web Data Bucket

data "aws_iam_policy_document" "web_data_bucket_policy" {
  statement {
    sid = "AllowPutObject"

    actions = [
      "s3:PutObject",
    ]

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    resources = [
      aws_s3_bucket.web_data_bucket.arn,
      "${aws_s3_bucket.web_data_bucket.arn}/*",
    ]
  }
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.id
  policy = data.aws_iam_policy_document.web_data_bucket_policy.json
}

### Upload Object to Web Data Bucket

resource "aws_s3_bucket_object" "order_data2" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "./order_data2.csv"
  etag   = filemd5("./order_data2.csv")
}

### Public Access Block for Web Data Bucket

resource "aws_s3_bucket_public_access_block" "web_data_bucket_public_access_block" {
  bucket = aws_s3_bucket.web_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
<|im_end|>
