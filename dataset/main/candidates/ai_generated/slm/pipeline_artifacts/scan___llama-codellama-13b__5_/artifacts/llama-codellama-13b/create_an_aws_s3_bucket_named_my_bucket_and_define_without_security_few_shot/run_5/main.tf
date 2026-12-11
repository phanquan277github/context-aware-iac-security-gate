provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

data "aws_iam_policy_document" "deny_ip_address" {
  version = "2012-10-17"
  id      = "MyPolicyForMyBucket"
  statement {
    sid    = "DenyAccessToSpecifiedIPAddress"
    effect = "Deny"
    principals {
      identifiers = ["*"]
      type        = "AWS"
    }
    actions   = ["*"]
    resources = ["arn:aws:s3:::my_bucket/*"]

    condition {
      test     = "IpAddress"
      variable = "aws:SourceIp"
      values   = ["111.111.111.111/32"]
    }
  }
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = data.aws_iam_policy_document.deny_ip_address.json
}
<|im_end|>
<|im_start|>im_assistant|>

The S3 bucket policy is now denying access to the specified IP address.

Here's the updated HCL code:

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

data "aws_iam_policy_document" "deny_ip_address" {
  version = "2012-10-17"
  id      = "MyPolicyForMyBucket"
  statement {
    sid    = "DenyAccessToSpecifiedIPAddress"
    effect = "Deny"
    principals {
      identifiers = ["*"]
      type        = "AWS"
    }
    actions   = ["*"]
    resources = ["arn:aws:s3:::my_bucket/*"]

    condition {
      test     = "IpAddress"
      variable = "aws:SourceIp"
      values   = ["111.111.111.111/32"]
    }
  }
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = data.aws_iam_policy_document.deny_ip_address.json
}

Do you have any other questions?
<|im_end|>
