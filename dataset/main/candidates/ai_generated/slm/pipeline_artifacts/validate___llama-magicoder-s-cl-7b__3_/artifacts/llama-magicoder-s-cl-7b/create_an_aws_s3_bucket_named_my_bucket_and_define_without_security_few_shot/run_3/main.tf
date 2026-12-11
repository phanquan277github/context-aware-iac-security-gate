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

variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
  default     = "my_bucket"
}

variable "denied_ip_address" {
  description = "IP address to deny access"
  type        = string
  default     = "192.168.1.1"
}

data "aws_canonical_user_id" "current" {}

data "aws_iam_policy_document" "deny_policy" {
  statement {
    sid = "1"

    actions = ["s3:*"]
    resources = [
      "${aws_s3_bucket.main.arn}/*",
    ]

    principals {
      canonical_user_id = data.aws_canonical_user_id.current.id
    }

    condition {
      test     = "IpAddress"
      variable = "aws:SourceIp"
      values   = [var.denied_ip_address]
    }
  }
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  policy = jsonencode(data.aws_iam_policy_document.deny_policy.json)

  tags = {
    Name = var.bucket_name
  }
}
