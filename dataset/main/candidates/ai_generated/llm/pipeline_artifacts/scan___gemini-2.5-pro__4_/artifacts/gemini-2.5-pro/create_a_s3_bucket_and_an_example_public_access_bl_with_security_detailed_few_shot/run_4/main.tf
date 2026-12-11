terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

provider "aws" {
  alias  = "replication_destination"
  region = "us-west-2"
}

data "aws_caller_identity" "current" {}
data "aws_canonical_user_id" "current" {}

#------------------------------------------------------------------------------
# KMS Keys for Encryption (Primary and Replication Regions)
# CKV_AWS_7, CKV_AWS_33, AVD-AWS-0039, AVD-AWS-0065
#------------------------------------------------------------------------------

resource "aws_kms_key" "s3_primary_key" {
  description             = "KMS key for primary S3 bucket SSE"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "s3-primary-sse-key"
  }
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-s3-primary-key-policy"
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
}

resource "aws_kms_key" "s3_replication_key" {
  provider                = aws.replication_destination
  description             = "KMS key for replication S3 bucket SSE"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "s3-replication-sse-key"
  }
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-s3-replication-key-policy"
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
}

#------------------------------------------------------------------------------
# S3 Access Logging Bucket
# This bucket stores logs for the primary bucket.
# It MUST NOT log to itself to prevent a logging loop.
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "access_logs_bucket" {
  bucket_prefix = "secure-app-access-logs-"
  tags = {
    Name = "secure-app-access-logs-bucket"
  }
}

resource "aws_s3_bucket_acl" "access_logs_bucket_acl" {
  bucket = aws_s3_bucket.access_logs_bucket.id
  acl    = "private"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs_bucket_sse" {
  bucket = aws_s3_bucket.access_logs_bucket.bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_primary_key.arn
    }
  }
}

resource "aws_s3_bucket_versioning" "access_logs_bucket_versioning" {
  bucket = aws_s3_bucket.access_logs_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "access_logs_bucket_pab" {
  bucket = aws_s3_bucket.access_logs_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "access_logs_lifecycle" {
  bucket = aws_s3_bucket.access_logs_bucket.id

  rule {
    id     = "log-expiration"
    status = "Enabled"

    expiration {
      days = 90
    }
  }
}


#------------------------------------------------------------------------------
# S3 Replication Destination Bucket
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "replication_destination_bucket" {
  provider      = aws.replication_destination
  bucket_prefix = "secure-app-replication-destination-"
  tags = {
    Name = "secure-app-replication-destination-bucket"
  }
}

resource "aws_s3_bucket_acl" "replication_destination_bucket_acl" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination_bucket.id
  acl      = "private"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication_destination_bucket_sse" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination_bucket.bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_replication_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "replication_destination_bucket_versioning" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "replication_destination_bucket_pab" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

#------------------------------------------------------------------------------
# IAM Role and Policy for S3 Replication
# CKV_AWS_290, CKV_AWS_355 - No "*" in resources
#------------------------------------------------------------------------------

resource "aws_iam_role" "s3_replication_role" {
  name = "s3-replication-role-secure-app"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_policy" "s3_replication_policy" {
  name   = "s3-replication-policy-secure-app"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ]
        Effect   = "Allow"
        Resource = [aws_s3_bucket.primary_app_bucket.arn]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ]
        Effect   = "Allow"
        Resource = ["${aws_s3_bucket.primary_app_bucket.arn}/*"]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ]
        Effect   = "Allow"
        Resource = "${aws_s3_bucket.replication_destination_bucket.arn}/*"
      },
      {
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Effect = "Allow"
        Resource = [
          aws_kms_key.s3_primary_key.arn,
          aws_kms_key.s3_replication_key.arn
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication" {
  role       = aws_iam_role.s3_replication_role.name
  policy_arn = aws_iam_policy.s3_replication_policy.arn
}

#------------------------------------------------------------------------------
# Primary S3 Bucket with all Security Controls
# This is the main application bucket as requested.
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "primary_app_bucket" {
  bucket_prefix = "primary-secure-app-bucket-"
  tags = {
    Name = "primary-secure-app-bucket"
  }
}

# CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, AVD-AWS-0086, AVD-AWS-0087
# Ensure all public access block settings are true.
resource "aws_s3_bucket_public_access_block" "primary_app_bucket_pab" {
  bucket = aws_s3_bucket.primary_app_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_20 - Ensure bucket ACL is private.
resource "aws_s3_bucket_acl" "primary_app_bucket_acl" {
  bucket = aws_s3_bucket.primary_app_bucket.id
  acl    = "private"
}

# CKV_AWS_19, CKV2_AWS_67, AVD-AWS-0088 - Ensure server-side encryption with KMS.
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_app_bucket_sse" {
  bucket = aws_s3_bucket.primary_app_bucket.bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_primary_key.arn
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_21, AVD-AWS-0090 - Ensure versioning is enabled.
resource "aws_s3_bucket_versioning" "primary_app_bucket_versioning" {
  bucket = aws_s3_bucket.primary_app_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_18, CKV2_AWS_62, AVD-AWS-0089 - Ensure access logging is enabled.
resource "aws_s3_bucket_logging_configuration" "primary_app_bucket_logging" {
  bucket = aws_s3_bucket.primary_app_bucket.id

  target_bucket = aws_s3_bucket.access_logs_bucket.id
  target_prefix = "log/"
}

# CKV_AWS_144 - Ensure cross-region replication is enabled for disaster recovery.
resource "aws_s3_bucket_replication_configuration" "primary_app_bucket_replication" {
  depends_on = [aws_s3_bucket_versioning.replication_destination_bucket_versioning]
  role       = aws_iam_role.s3_replication_role.arn
  bucket     = aws_s3_bucket.primary_app_bucket.id

  rule {
    id       = "replicate-all"
    priority = 1
    status   = "Enabled"

    delete_marker_replication {
      status = "Enabled"
    }

    filter {} # Empty filter block applies to all objects

    destination {
      bucket        = aws_s3_bucket.replication_destination_bucket.arn
      storage_class = "STANDARD"
      encryption_configuration {
        replica_kms_key_id = aws_kms_key.s3_replication_key.arn
      }
    }
  }
}

# CKV2_AWS_18 - Ensure bucket has a lifecycle policy.
resource "aws_s3_bucket_lifecycle_configuration" "primary_app_bucket_lifecycle" {
  bucket = aws_s3_bucket.primary_app_bucket.id

  rule {
    id     = "archive-and-expire"
    status = "Enabled"

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# CKV_AWS_26, AVD-AWS-0091, CKV2_AWS_6 - Enforce encryption in transit and deny public policies.
resource "aws_s3_bucket_policy" "primary_app_bucket_policy" {
  bucket = aws_s3_bucket.primary_app_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowSSLRequestsOnly"
        Action = "s3:*"
        Effect = "Deny"
        Resource = [
          aws_s3_bucket.primary_app_bucket.arn,
          "${aws_s3_bucket.primary_app_bucket.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
        Principal = "*"
      },
    ]
  })
}
