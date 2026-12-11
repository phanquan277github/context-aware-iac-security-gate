provider "aws" {
  region = "us-west-2"  # Specify the desired AWS region
}

resource "aws_kms_key" "example_key" {
  description             = "Example KMS Key for S3 Bucket Encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  policy                  = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Allow administration of the key",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::123456789012:root"
      },
      "Action": [
        "kms:Create*",
        "kms:Describe*",
        "kms:Enable*",
        "kms:Disable*",
        "kms:Update*",
        "kms:List*",
        "kms:ImportKeyMaterial",
        "kms:GetKeyPolicy",
        "kms:GetKeyRotationStatus",
        "kms:SetKeyRotationStatus"
      ],
      "Resource": "*"
    },
    {
      "Sid": "Allow use of the key",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::123456789012:root"
      },
      "Action": [
        "kms:Encrypt",
        "kms:Decrypt",
        "kms:ReEncrypt*",
        "kms:GenerateDataKey*",
        "kms:DescribeKey"
      ],
      "Resource": "*"
    }
  ]
}
POLICY
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-unique-bucket-name"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.example_key.arn
      }
    }
  }
}
