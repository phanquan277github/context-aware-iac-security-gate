# This is an example of a Terraform HCL code for AWS S3 bucket

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "example" {
  bucket = "bucket_name-${var.bucket_suffix}"
  acl    = "private"

  tags = {
    Name        = "Example bucket"
    Environment = "Production"
  }

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id      = "lifecycle_rule_example"
    enabled = true

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "web_bucket_name-${var.bucket_suffix}"
  acl = "public-read"

  tags = {
    Name        = "Web bucket"
    Environment = "Production"
  }

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id      = "lifecycle_rule_example"
    enabled = true

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }
  }

  bucket_policy = <<POLICY
  {
    "Version": "2012-10-17",
    "Statement": [
      {
        "Sid": "AllowPublicGet",
        "Effect": "Allow",
        "Principal": "*",
        "Action": "s3:GetObject",
        "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data.bucket}/*"
      }
    ]
  }
  POLICY
}

resource "aws_s3_bucket_object" "example_object" {
  bucket = aws_s3_bucket.web_data.bucket
  key    = "order_data2.csv"
  source = "path/to/order_data2.csv"
}

resource "aws_s3_bucket_public_access_block" "example" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
<|im_end|>
