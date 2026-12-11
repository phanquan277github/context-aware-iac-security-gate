resource "aws_s3_bucket" "example" {
  bucket = "my_bucket"
}

data "aws_iam_policy_document" "example" {
  version = "2012-10-17"
  statement {
    sid = "deny-all-from-specific-ip"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["10.0.0.0/8"]
    }
    actions   = ["*"]
    resources = ["*"]
  }
}

resource "aws_s3_bucket_policy" "example" {
  bucket = aws_s3_bucket.example.id
  policy = data.aws_iam_policy_document.example.json
}
