provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "my_key" {
  description             = "KMS key for encrypting S3 bucket"
  deletion_window_in_days = 10
  policy                 = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Enable IAM User Permissions",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::${var.account_id}:root"
      },
      "Action": "kms:*",
      "Resource": "*"
    }
  ]
}
POLICY
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-unique-s3-bucket-name"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.my_key.arn
        s3_bucket_key_enabled = true
      }
    }
  }

  tags = {
    Name        = "My S3 Bucket"
    Environment = "Production"
  }
}
