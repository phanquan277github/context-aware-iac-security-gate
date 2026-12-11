resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"

  versioning {
    enabled = true
  }
}

data "aws_iam_policy_document" "my_bucket_policy" {
  statement {
    sid       = "DenyIPAddress"
    effect    = "Deny"
    resources = ["*"]

    principals {
      identifiers = ["192.168.0.1"]
      type        = "AWS"
    }

    actions = ["s3:*"]
  }
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = data.aws_iam_policy_document.my_bucket_policy.json
}
