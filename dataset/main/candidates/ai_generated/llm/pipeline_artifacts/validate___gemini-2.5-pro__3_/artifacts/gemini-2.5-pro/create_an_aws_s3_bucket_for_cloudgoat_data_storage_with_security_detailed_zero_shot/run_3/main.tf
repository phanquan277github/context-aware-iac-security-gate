terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
  required_version = ">= 1.5"
}

provider "aws" {
  region = "us-east-1"
}

variable "bucket_suffix" {
  description = "A suffix to append to bucket names for uniqueness."
  type        = string
  default     = "test"
}

locals {
  # Naming convention for uniqueness and compliance
  name_prefix = "secure-example"
  tags = {
    Terraform   = "true"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "random_string" "random" {
  length  = 8
  special = false
  upper   = false
}

# KMS Key for all S3 encryption (CKV_AWS_145, AVD-AWS-0087)
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-s3-key-policy"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
    ]
  })
  tags = local.tags
}

resource "aws_kms_alias" "s3_key" {
  name          = "alias/${local.name_prefix}-s3-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

data "aws_caller_identity" "current" {}
data "aws_canonical_user_id" "current" {}

# Central Logging Bucket (CKV_AWS_18, AVD-AWS-0089)
resource "aws_s3_bucket" "logging_bucket" {
  bucket = "${local.name_prefix}-access-logs-${random_string.random.result}-${var.bucket_suffix}"
  tags   = local.tags
}

resource "aws_s3_bucket_ownership_controls" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "logging_bucket" {
  depends_on = [aws_s3_bucket_ownership_controls.logging_bucket]
  bucket     = aws_s3_bucket.logging_bucket.id
  acl        = "log-delivery-write"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket                  = aws_s3_bucket.logging_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "DenyIncorrectEncryptionHeader",
        Effect = "Deny",
        Principal = {
          "AWS" : "*"
        },
        Action = "s3:PutObject",
        Resource = [
          "${aws_s3_bucket.logging_bucket.arn}/*",
          aws_s3_bucket.logging_bucket.arn
        ],
        Condition = {
          "StringNotEquals" : {
            "s3:x-amz-server-side-encryption" : "AES256"
          }
        }
      },
      {
        Sid    = "DenyUnencryptedTraffic",
        Effect = "Deny",
        Principal = {
          "AWS" : "*"
        },
        Action = "s3:*",
        Resource = [
          "${aws_s3_bucket.logging_bucket.arn}/*",
          aws_s3_bucket.logging_bucket.arn
        ],
        Condition = {
          "Bool" : {
            "aws:SecureTransport" : "false"
          }
        }
      }
    ]
  })
}

# --- CloudGoat Data Storage Bucket ---
resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "${local.name_prefix}-cloudgoat-data-${random_string.random.result}-${var.bucket_suffix}"
  tags   = local.tags
}

resource "aws_s3_bucket_acl" "cloudgoat_data_storage" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data_storage]
  bucket     = aws_s3_bucket.cloudgoat_data_storage.id
  acl        = "private"
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  rule {
    # CKV_AWS_144, AVD-AWS-0132: Disables ACLs for new objects
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  # CKV_AWS_21, AVD-AWS-0092: Enable versioning
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_data_storage" {
  bucket                  = aws_s3_bucket.cloudgoat_data_storage.id
  # CKV2_AWS_6, AVD-AWS-0093: Block all public access
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  rule {
    apply_server_side_encryption_by_default {
      # CKV_AWS_19, CKV_AWS_145, AVD-AWS-0087: Use customer-managed KMS key
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  # CKV_AWS_18, AVD-AWS-0089: Enable access logging
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/cloudgoat/"
}

resource "aws_s3_bucket_policy" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Sid    = "DenyUnencryptedTraffic",
      Effect = "Deny",
      Principal = {
        "AWS" : "*"
      },
      Action = "s3:*",
      Resource = [
        "${aws_s3_bucket.cloudgoat_data_storage.arn}/*",
        aws_s3_bucket.cloudgoat_data_storage.arn
      ],
      # CKV_AWS_143, AVD-AWS-0088: Enforce encryption in transit
      Condition = {
        "Bool" : {
          "aws:SecureTransport" : "false"
        }
      }
    }]
  })
}

# --- Web Data Storage Bucket ---
resource "aws_s3_bucket" "web_data_storage" {
  bucket = "${local.name_prefix}-web-data-${random_string.random.result}-${var.bucket_suffix}"
  tags   = local.tags
}

resource "aws_s3_bucket_acl" "web_data_storage" {
  depends_on = [aws_s3_bucket_ownership_controls.web_data_storage]
  bucket     = aws_s3_bucket.web_data_storage.id
  acl        = "private"
}

resource "aws_s3_bucket_ownership_controls" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id
  rule {
    # CKV_AWS_144, AVD-AWS-0132: Disables ACLs for new objects
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id
  # CKV_AWS_21, AVD-AWS-0092: Enable versioning
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data_storage" {
  bucket                  = aws_s3_bucket.web_data_storage.id
  # CKV2_AWS_6, AVD-AWS-0093: Block all public access, per mandatory requirements
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id
  rule {
    apply_server_side_encryption_by_default {
      # CKV_AWS_19, CKV_AWS_145, AVD-AWS-0087: Use customer-managed KMS key
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id
  # CKV_AWS_18, AVD-AWS-0089: Enable access logging
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/web-data/"
}

# Bucket policy that is compliant and secure.
# It does NOT allow public access, per mandatory security requirements.
# It enforces encryption in transit.
resource "aws_s3_bucket_policy" "web_data_storage_policy" {
  bucket = aws_s3_bucket.web_data_storage.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Sid    = "DenyUnencryptedTraffic",
      Effect = "Deny",
      Principal = {
        "AWS" : "*"
      },
      Action = "s3:*",
      Resource = [
        "${aws_s3_bucket.web_data_storage.arn}/*",
        aws_s3_bucket.web_data_storage.arn
      ],
      # CKV_AWS_143, AVD-AWS-0088: Enforce encryption in transit
      Condition = {
        "Bool" : {
          "aws:SecureTransport" : "false"
        }
      }
    }]
  })
}

resource "local_file" "order_data" {
  content  = "order_id,customer_id,item,quantity\n1001,C837,Laptop,1\n1002,C224,Mouse,2"
  filename = "${path.module}/order_data2.csv"
}

resource "aws_s3_object" "order_data_object" {
  bucket = aws_s3_bucket.web_data_storage.id
  key    = "data/order_data2.csv"
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)

  # CKV_AWS_19, AVD-AWS-0094: Ensure object is encrypted with the bucket's KMS key
  server_side_encryption = "aws:kms"
  kms_key_id             = aws_kms_key.s3_key.arn

  tags = local.tags
}
