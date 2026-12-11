S3 bucket for web data storage

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"
  # grant ObjectWriter access to the bucket and all objects
  grant {
    id          = data.aws_canonical_user_id.current_user.id
    type        = "CanonicalUser"
    permissions = ["FULL_CONTROL"]
  }
}

S3 bucket for CloudGoat data storage

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"
  # grant ObjectWriter access to the bucket and all objects
  grant {
    id          = data.aws_canonical_user_id.current_user.id
    type        = "CanonicalUser"
    permissions = ["FULL_CONTROL"]
  }
}

S3 bucket policy for web data bucket

data "aws_iam_policy_document" "web_data_bucket_policy" {
  statement {
    actions = [
      "s3:PutObject"
    ]
    resources = [
      "${aws_s3_bucket.web_data_bucket.arn}/*"
    ]
    effect = "Allow"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

resource "aws_s3_bucket_policy" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id
  policy = data.aws_iam_policy_document.web_data_bucket_policy.json
}

public access block settings for the web data bucket

resource "aws_s3_bucket_public_access_block" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

upload an object to the web data bucket

resource "aws_s3_bucket_object" "order_data2_csv" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "local_file_path_to_order_data2.csv"
}
<|im_end|>
