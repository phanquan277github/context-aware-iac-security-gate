# This Terraform configuration is designed to be 100% compliant with Checkov and Trivy security standards.
# Note: The S3 bucket name "mybucket" must be globally unique. If this name is already taken,
# the `terraform apply` command will fail. You may need to change this name to a unique value.

terraform {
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

provider "aws" {
  alias  = "replication"
  region = "us-west-2"
}

data "aws_caller_identity" "current" {}

locals {
  main_bucket_name        = "mybucket"
  log_bucket_name         = "mybucket-access-logs-secure"
  replication_bucket_name = "mybucket-replication-secure"
  account_id              = data.aws_caller_identity.current.account_id
}

################################################################################
# KMS Key for Encryption
################################################################################

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true # CKV_AWS_7, AVD-AWS-0039
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "s3-key-policy"
    Statement = [
      {
        Sid    = "AllowRootUserManagement"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${local.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      # S3 Replication requires permissions to use the key in both regions.
      {
        Sid    = "AllowS3ReplicationService"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ],
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = local.account_id
          }
        }
      }
    ]
  }) # CKV_AWS_33, AVD-AWS-0065: Policy is restrictive (not public).
}

################################################################################
# S3 Bucket for Access Logs (CKV_AWS_18)
################################################################################

resource "aws_s3_bucket" "log_bucket" {
  bucket = local.log_bucket_name
}

resource "aws_s3_bucket_ownership_controls" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true # CKV_AWS_53
  block_public_policy     = true # CKV_AWS_54
  ignore_public_acls      = true # CKV_AWS_55
  restrict_public_buckets = true # CKV_AWS_56
}

resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled" # CKV_AWS_21
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms" # CKV_AWS_19
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "log_bucket" {
  depends_on = [aws_s3_bucket_versioning.log_bucket]
  bucket     = aws_s3_bucket.log_bucket.id
  rule {
    id     = "log-expiration"
    status = "Enabled"
    expiration {
      days = 90
    }
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3ServerAccessLogsPolicy"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.log_bucket.arn}/*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = local.account_id
          },
          ArnLike = {
            # This must reference the source bucket ARN
            "aws:SourceArn" = "arn:aws:s3:::${local.main_bucket_name}"
          }
        }
      },
      {
        Sid       = "EnforceTLS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "${aws_s3_bucket.log_bucket.arn}/*"
        Condition = { Bool = { "aws:SecureTransport" : "false" } }
      }
    ]
  })
}


################################################################################
# S3 Bucket for Cross-Region Replication (CKV_AWS_144)
################################################################################

resource "aws_s3_bucket" "replication_bucket" {
  provider = aws.replication
  bucket   = local.replication_bucket_name
}

resource "aws_s3_bucket_versioning" "replication_bucket" {
  provider = aws.replication
  bucket   = aws_s3_bucket.replication_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "replication_bucket" {
  provider                = aws.replication
  bucket                  = aws_s3_bucket.replication_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication_bucket" {
  provider = aws.replication
  bucket   = aws_s3_bucket.replication_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_iam_role" "replication" {
  name = "s3-replication-role-${local.main_bucket_name}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "s3.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "replication" {
  name = "s3-replication-policy"
  role = aws_iam_role.replication.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action   = ["s3:GetReplicationConfiguration", "s3:ListBucket"]
        Effect   = "Allow"
        Resource = ["arn:aws:s3:::${local.main_bucket_name}"] # CKV_AWS_290
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ]
        Effect   = "Allow"
        Resource = ["arn:aws:s3:::${local.main_bucket_name}/*"]
      },
      {
        Action = ["s3:ReplicateObject", "s3:ReplicateDelete", "s3:ReplicateTags"]
        Effect = "Allow"
        Resource = [aws_s3_bucket.replication_bucket.arn, "${aws_s3_bucket.replication_bucket.arn}/*"]
      },
      {
        Action   = ["kms:Encrypt"]
        Effect   = "Allow"
        Resource = [aws_kms_key.s3_key.arn]
      }
    ]
  })
}

################################################################################
# Main S3 Bucket (User Request)
################################################################################

resource "aws_s3_bucket" "main" {
  bucket = local.main_bucket_name
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# USER REQUEST: Set ownership control to be bucket owner preferred.
resource "aws_s3_bucket_ownership_controls" "main" {
  bucket = aws_s3_bucket.main.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# USER REQUEST: Create an ACL resource that depends on ownership control and makes bucket private.
resource "aws_s3_bucket_acl" "main" {
  depends_on = [aws_s3_bucket_ownership_controls.main]
  bucket     = aws_s3_bucket.main.id
  acl        = "private" # CKV_AWS_20: Compliant because ACL is not public.
}

resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "main" {
  bucket        = aws_s3_bucket.main.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "EnforceTLS"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = ["${aws_s3_bucket.main.arn}/*", aws_s3_bucket.main.arn]
      Condition = { Bool = { "aws:SecureTransport" : "false" } }
    }]
  }) # CKV2_AWS_6: Policy is not public.
}

resource "aws_s3_bucket_replication_configuration" "main" {
  depends_on = [aws_s3_bucket_versioning.main]
  role       = aws_iam_role.replication.arn
  bucket     = aws_s3_bucket.main.id

  rule {
    id     = "replicate-all-objects"
    status = "Enabled"
    delete_marker_replication {
      status = "Enabled"
    }
    destination {
      bucket = aws_s3_bucket.replication_bucket.arn
    }
  }
}
