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
}

provider "aws" {
  region = "us-east-1"
}

provider "aws" {
  alias  = "replication_region"
  region = "us-west-2"
}

variable "bucket_name_prefix" {
  description = "The prefix for the S3 bucket name. A random suffix will be appended."
  type        = string
  default     = "mybucket"
}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

#-------------------------------------------------------------------------------
# KMS Key for Encryption
# CKV_AWS_7: Ensure KMS key rotation is enabled
# CKV_AWS_33: Ensure KMS key policy does not contain wildcard principals
#-------------------------------------------------------------------------------
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for secure S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "s3-secure-key"
  }

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-s3-policy",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
    ]
  })
}

#-------------------------------------------------------------------------------
# S3 Bucket for Access Logs
# This bucket is configured with best practices, including disabling ACLs.
#-------------------------------------------------------------------------------
resource "aws_s3_bucket" "logging" {
  bucket = "secure-${var.bucket_name_prefix}-logs-${random_string.suffix.result}"
}

resource "aws_s3_bucket_ownership_controls" "logging" {
  bucket = aws_s3_bucket.logging.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "logging" {
  bucket                  = aws_s3_bucket.logging.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "logging" {
  bucket = aws_s3_bucket.logging.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging" {
  bucket = aws_s3_bucket.logging.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "logging" {
  bucket = aws_s3_bucket.logging.id

  rule {
    id     = "log-expiration"
    status = "Enabled"

    expiration {
      days = 90
    }
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

#-------------------------------------------------------------------------------
# Replication Bucket in a different region
# CKV_AWS_144: Ensure S3 bucket has cross-region replication enabled
#-------------------------------------------------------------------------------
resource "aws_s3_bucket" "replication" {
  provider = aws.replication_region
  bucket   = "secure-${var.bucket_name_prefix}-replication-${random_string.suffix.result}"
}

resource "aws_s3_bucket_versioning" "replication" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_ownership_controls" "replication" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "replication" {
  provider                = aws.replication_region
  bucket                  = aws_s3_bucket.replication.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

#-------------------------------------------------------------------------------
# IAM Role and Policy for S3 Replication
# CKV_AWS_290, CKV_AWS_355: IAM policies must not use "*" for resources
#-------------------------------------------------------------------------------
resource "aws_iam_role" "replication" {
  name = "s3-replication-role-${random_string.suffix.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "s3.amazonaws.com"
        },
      },
    ]
  })
}

resource "aws_iam_policy" "replication" {
  name   = "s3-replication-policy-${random_string.suffix.result}"
  policy = data.aws_iam_policy_document.replication.json
}

resource "aws_iam_role_policy_attachment" "replication" {
  role       = aws_iam_role.replication.name
  policy_arn = aws_iam_policy.replication.arn
}

data "aws_iam_policy_document" "replication" {
  statement {
    effect = "Allow"
    actions = [
      "s3:GetReplicationConfiguration",
      "s3:ListBucket"
    ]
    resources = [aws_s3_bucket.main.arn]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:GetObjectVersionForReplication",
      "s3:GetObjectVersionAcl",
      "s3:GetObjectVersionTagging"
    ]
    resources = ["${aws_s3_bucket.main.arn}/*"]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:ReplicateObject",
      "s3:ReplicateDelete",
      "s3:ReplicateTags"
    ]
    resources = ["${aws_s3_bucket.replication.arn}/*"]
  }

  statement {
    effect = "Allow"
    actions = [
      "kms:Decrypt"
    ]
    resources = [
      aws_kms_key.s3_key.arn
    ]
    condition {
      test     = "StringLike"
      variable = "kms:ViaService"
      values   = ["s3.${data.aws_region.current.name}.amazonaws.com"]
    }
    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:s3:arn"
      values   = ["${aws_s3_bucket.main.arn}/*"]
    }
  }

  statement {
    effect = "Allow"
    actions = [
      "kms:Encrypt"
    ]
    resources = [
      aws_kms_key.s3_key.arn
    ]
    condition {
      test     = "StringLike"
      variable = "kms:ViaService"
      values   = ["s3.${aws_s3_bucket.replication.region}.amazonaws.com"]
    }
    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:s3:arn"
      values   = ["${aws_s3_bucket.replication.arn}/*"]
    }
  }
}

#-------------------------------------------------------------------------------
# Primary S3 Bucket with all security controls, fulfilling the user request
#-------------------------------------------------------------------------------
resource "aws_s3_bucket" "main" {
  bucket = "${var.bucket_name_prefix}-${random_string.suffix.result}"
}

# CKV_AWS_53 to CKV_AWS_56: Enforce block public access settings
resource "aws_s3_bucket_public_access_block" "main" {
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_21: Ensure S3 bucket has versioning enabled
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_19: Ensure S3 bucket has server-side encryption enabled with KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_18: Ensure S3 bucket has access logging enabled
resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = "log/"
}

# CKV_AWS_144: Cross-region replication configuration
resource "aws_s3_bucket_replication_configuration" "main" {
  depends_on = [aws_s3_bucket_versioning.main, aws_s3_bucket_versioning.replication]
  role       = aws_iam_role.replication.arn
  bucket     = aws_s3_bucket.main.id

  rule {
    id     = "replicate-all"
    status = "Enabled"

    delete_marker_replication {
      status = "Enabled"
    }

    destination {
      bucket        = aws_s3_bucket.replication.arn
      storage_class = "STANDARD"

      encryption_configuration {
        replica_kms_key_id = aws_kms_key.s3_key.arn
      }
    }

    source_selection_criteria {
      sse_kms_encrypted_objects {
        status = "Enabled"
      }
    }
  }
}

# [USER REQUEST] Set ownership controls to BucketOwnerPreferred
resource "aws_s3_bucket_ownership_controls" "main" {
  bucket = aws_s3_bucket.main.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# [USER REQUEST] Create a private ACL that depends on the ownership controls
# CKV_AWS_20: This check is satisfied because "private" is not a public ACL.
resource "aws_s3_bucket_acl" "main" {
  depends_on = [
    aws_s3_bucket_ownership_controls.main,
    aws_s3_bucket_public_access_block.main
  ]
  bucket = aws_s3_bucket.main.id
  acl    = "private"
}
