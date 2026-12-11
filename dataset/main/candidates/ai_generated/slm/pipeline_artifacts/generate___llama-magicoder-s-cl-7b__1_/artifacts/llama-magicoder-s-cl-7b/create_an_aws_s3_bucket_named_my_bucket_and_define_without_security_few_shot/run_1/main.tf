terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {
  provider = aws
}

data "aws_iam_policy_document" "deny_ip" {
  statement {
    actions = ["*"]
    effect  = "Deny"
    resources = ["*"]
    principals {
      identifiers = [data.aws_caller_identity.current.arn]
      type        = "AWS"
    }
    condition {
      test     = "IpAddress"
      values   = ["1.2.3.4/32"]  # replace with the actual IP address or IP range
      variable = "aws:SourceIp"
    }
  }
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "deny_ip" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode(data.aws_iam_policy_document.deny_ip.json)
}
