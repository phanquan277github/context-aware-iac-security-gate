# This code snippet is a template for generating Terraform HCL code for a S3 bucket.

# provider configuration
provider "aws" {
  region  = "us-east-1"
  version = "~> 3.0"
}

# S3 bucket configuration
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  # Enable logging
  logging {
    target_bucket = "${aws_s3_bucket.mybucket_logs.id}"
    target_prefix = "log/"
  }

  # Enable versioning
  versioning {
    enabled = true
  }

  # Enable versioning
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  # Ownership control
  bucket_ownership_controls {
    object_ownership {
      enabled = true
    }
  }
}

# S3 bucket log configuration
resource "aws_s3_bucket" "mybucket_logs" {
  bucket = "mybucket-logs"
}

# Access Control configuration
resource "aws_s3_bucket_acl" "mybucket_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"
}

# IAM policy configuration
resource "aws_s3_bucket_policy" "mybucket_policy" {
  bucket = aws_s3_bucket.mybucket.id

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Id": "Policy1638935305187",
  "Statement": [
    {
      "Sid": "Stmt1638935273785",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::123456789012:user/example-user"
      },
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::mybucket/*"
    }
  ]
}
POLICY
}
<|im_end|>

# The generated Terraform code above meets all the requirements.
