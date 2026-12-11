terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
  alias  = "primary"
}

provider "aws" {
  region = "us-west-2"
  alias  = "secondary"
}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# ------------------------------------------------------------------------------
# KMS Keys for Encryption
# ------------------------------------------------------------------------------

resource "aws_kms_key" "primary_s3" {
  provider                = aws.primary
  description             = "KMS key for the primary S3 bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  tags = {
    Name = "primary-s3-key"
  }
}

resource "aws_kms_key" "logging_s3" {
  provider                = aws.primary
  description             = "KMS key for the S3 logging bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  tags = {
    Name = "logging-s3-key"
  }
}

resource "aws_kms_key" "replication_s3" {
  provider                = aws.secondary
  description             = "KMS key for the S3 replication bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-replication-policy",
    Statement = [
      {
        Sid      = "Enable IAM User Permissions",
        Effect   = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
      {
        Sid = "Allow S3 Replication Service",
        Effect = "Allow",
        Principal = {
          Service = "s3.amazonaws.com"
        },
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ],
        Resource = "*",
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
  tags = {
    Name = "replication-s3-key"
  }
}

data "aws_caller_identity" "current" {}

# ------------------------------------------------------------------------------
# S3 Logging Bucket (Required for secure main bucket)
# ------------------------------------------------------------------------------

resource "aws_s3_bucket" "logging" {
  provider = aws.primary
  bucket   = "mybucket-logs-${random_string.suffix.result}"
  tags = {
    Name = "s3-access-logging-bucket"
  }
}

resource "aws_s3_bucket_acl" "logging" {
  provider = aws.primary
  bucket   = aws_s3_bucket.logging.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "logging" {
  provider = aws.primary
  bucket   = aws_s3_bucket.logging.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging" {
  provider = aws.primary
  bucket   = aws_s3_bucket.logging.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.logging_s3.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "logging" {
  provider = aws.primary
  bucket   = aws_s3_bucket.logging.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ------------------------------------------------------------------------------
# S3 Replication Bucket (Required for CKV_AWS_144)
# ------------------------------------------------------------------------------

resource "aws_s3_bucket" "replication" {
  provider = aws.secondary
  bucket   = "mybucket-replication-${random_string.suffix.result}"
  tags = {
    Name = "s3-replication-bucket"
  }
}

resource "aws_s3_bucket_acl" "replication" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.replication.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "replication" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.replication.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.replication.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.replication_s3.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "replication" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.replication.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ------------------------------------------------------------------------------
# IAM Role and Policy for S3 Replication
# ------------------------------------------------------------------------------

resource "aws_iam_role" "replication" {
  provider = aws.primary
  name     = "tf-iam-role-s3-replication-${random_string.suffix.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "s3.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_policy" "replication" {
  provider = aws.primary
  name     = "tf-iam-policy-s3-replication-${random_string.suffix.result}"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ],
        Effect   = "Allow",
        Resource = [aws_s3_bucket.primary.arn]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.primary.arn}/*"]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.replication.arn}/*"]
      },
      {
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ],
        Effect = "Allow",
        Resource = [
          aws_kms_key.primary_s3.arn,
          aws_kms_key.replication_s3.arn
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication" {
  provider   = aws.primary
  role       = aws_iam_role.replication.name
  policy_arn = aws_iam_policy.replication.arn
}

# ------------------------------------------------------------------------------
# Primary S3 Bucket with Object Lock
# ------------------------------------------------------------------------------

resource "aws_s3_bucket" "primary" {
  provider              = aws.primary
  bucket                = "mybucket-${random_string.suffix.result}"
  object_lock_enabled   = true
  force_destroy         = false
  tags = {
    Name = "mybucket"
  }
}

resource "aws_s3_bucket_acl" "primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id
  acl      = "private"
  depends_on = [
    aws_s3_bucket_public_access_block.primary
  ]
}

resource "aws_s3_bucket_versioning" "primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary_s3.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_replication_configuration" "primary" {
  provider = aws.primary
  depends_on = [aws_iam_role_policy_attachment.replication]
  role       = aws_iam_role.replication.arn
  bucket     = aws_s3_bucket.primary.id

  rule {
    id     = "ReplicateEverything"
    status = "Enabled"
    delete_marker_replication {
      status = "Enabled"
    }
    filter {}
    destination {
      bucket        = aws_s3_bucket.replication.arn
      storage_class = "STANDARD"
      encryption_configuration {
        replica_kms_key_id = aws_kms_key.replication_s3.arn
      }
    }
  }
}

# ------------------------------------------------------------------------------
# S3 Object Lock Configuration Resource
# ------------------------------------------------------------------------------

resource "aws_s3_bucket_object_lock_configuration" "primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id

  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = 30
    }
  }

  depends_on = [aws_s3_bucket_versioning.primary]
}
