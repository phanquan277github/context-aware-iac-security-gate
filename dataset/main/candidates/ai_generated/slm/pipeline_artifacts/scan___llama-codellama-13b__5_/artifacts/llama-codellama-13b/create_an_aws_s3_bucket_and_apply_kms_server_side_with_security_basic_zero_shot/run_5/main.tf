# Configure the AWS provider
provider "aws" {
  region = "us-east-1"
}

# Create an AWS KMS key
resource "aws_kms_key" "this" {
  description = "Key for my-bucket"
  key_usage   = "ENCRYPT_DECRYPT"
  policy      = data.aws_iam_policy_document.this.json
}

# Create an AWS S3 bucket
resource "aws_s3_bucket" "this" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.this.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }

  tags = {
    Name        = "my-bucket"
    Environment = "dev"
  }
}

# Provide a policy for the AWS KMS key
data "aws_iam_policy_document" "this" {
  statement {
    sid    = "Allow access through the AWS KMS key"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::123456789012:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }
}
