# AWS provider configuration
provider "aws" {
  region = "us-west-2"
  profile = "default"
}

# Bucket for CloudGoat data storage
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat_test"
  acl    = "private"

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id      = "expiration-rule"
    enabled = true

    expiration {
      days = 30
    }
  }

  dynamic "server_side_encryption_configuration" {
    for_each = var.encryption_type == "aws-managed" ? [] : [1]

    content {
      rule {
        apply_server_side_encryption_by_default {
          kms_master_key_id = var.kms_master_key_id
          sse_algorithm     = "aws:kms"
        }
      }
    }
  }
}

# Bucket for web data storage
resource "aws_s3_bucket" "web_data" {
  bucket = "web_test"
  acl    = "public-read"

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id      = "expiration-rule"
    enabled = true

    expiration {
      days = 30
    }
  }

  dynamic "server_side_encryption_configuration" {
    for_each = var.encryption_type == "aws-managed" ? [] : [1]

    content {
      rule {
        apply_server_side_encryption_by_default {
          kms_master_key_id = var.kms_master_key_id
          sse_algorithm     = "aws:kms"
        }
      }
    }
  }

  # Public access block settings
  public_access_block {
    ignore_public_acls = true
    block_public_acls = true
    block_public_policy = true
  }

  # Bucket policy for S3:PutObject access
  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "s3-put-object-policy",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": [
        "arn:aws:s3:::${aws_s3_bucket.web_data.id}/*"
      ]
    }
  ]
}
POLICY
}

# Upload object to the web_data bucket
resource "aws_s3_bucket_object" "upload_object" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = "local_file_path.csv"
}

variable "encryption_type" {
  description = "The type of encryption to use for the bucket (aws-managed or customer-managed)"
  type = string
  default = "aws-managed"
}

variable "kms_master_key_id" {
  description = "For customer-managed encryption, specify the KMS master key ID"
  type = string
  default = null
}
|im_end|>
