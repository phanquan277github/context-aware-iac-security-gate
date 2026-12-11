provider "aws" {
  region = "us-east-1"
}

data "aws_iam_policy_document" "read_only" {
  statement {
    sid = "AllowReadAccess"

    actions = [
      "s3:ListBucket",
      "s3:GetObject",
    ]

    resources = [
      "arn:aws:s3:::example-bucket/*",
    ]
  }
}

resource "aws_iam_role" "read_only" {
  name               = "ReadOnly"
  assume_role_policy = data.aws_iam_policy_document.read_only.json
}
