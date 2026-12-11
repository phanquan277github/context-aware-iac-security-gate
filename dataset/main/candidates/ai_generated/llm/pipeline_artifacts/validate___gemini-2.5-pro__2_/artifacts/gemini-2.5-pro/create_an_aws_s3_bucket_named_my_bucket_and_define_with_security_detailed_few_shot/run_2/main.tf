terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
}

provider "aws" {
  region = var.aws_region_primary
  alias  = "primary"
}

provider "aws" {
  region = var.aws_region_replica
  alias  = "replica"
}

variable "bucket_name_prefix" {
  description = "The prefix for the S3 bucket name. A random suffix will be appended."
  type        = string
  default     = "my-bucket"
}

variable "denied_ip_address" {
  description = "The specific IP address (CIDR format) to deny access from."
  type        = string
  default     = "8.8.8.8/32"
}

variable "aws_region_primary" {
  description = "The primary AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "aws_region_replica" {
  description = "The replica AWS region for S3 cross-region replication."
  type        = string
  default     = "us-west-2"
}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

locals {
  bucket_name      = "${var.bucket_name_prefix}-${random_string.suffix.result}"
  log_bucket_name  = "${var.bucket_name_prefix}-logs-${random_string.suffix.result}"
  replica_bucket_name = "${var.bucket_name_prefix}-replica-${random_string.suffix.result}"
}

data "aws_caller_identity" "current" {}

data "aws_canonical_user_id" "current" {}

#---------------------------------------------------
# KMS Keys for Encryption
#---------------------------------------------------

resource "aws_kms_key" "primary_bucket_key" {
  provider                = aws.primary
  description             = "KMS key for the primary S3 bucket"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "${local.bucket_name}-key"
  }
}

resource "aws_kms_key" "replica_bucket_key" {
  provider                = aws.replica
  description             = "KMS key for the replica S3 bucket"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "${local.replica_bucket_name}-key"
  }
}

resource "aws_kms_key" "log_bucket_key" {
  provider                = aws.primary
  description             = "KMS key for the S3 log bucket"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "${local.log_bucket_name}-key"
  }
}

#---------------------------------------------------
# S3 Bucket for Access Logging
#---------------------------------------------------

resource "aws_s3_bucket" "log_bucket" {
  provider = aws.primary
  bucket   = local.log_bucket_name
}

resource "aws_s3_bucket_acl" "log_bucket_acl" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_encryption" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.log_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "log_bucket_lifecycle" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    expiration {
      days = 365
    }

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 90
      storage_class = "GLACIER_IR"
    }
  }
}

data "aws_iam_policy_document" "log_bucket_policy_doc" {
  statement {
    sid    = "AllowS3LogDelivery"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.log_bucket.arn}/*"]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.primary_bucket.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "log_bucket_policy" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id
  policy   = data.aws_iam_policy_document.log_bucket_policy_doc.json
}

#---------------------------------------------------
# S3 Replica Bucket (in replica region)
#---------------------------------------------------

resource "aws_s3_bucket" "replica_bucket" {
  provider = aws.replica
  bucket   = local.replica_bucket_name
}

resource "aws_s3_bucket_acl" "replica_bucket_acl" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_bucket.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "replica_bucket_versioning" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replica_bucket_encryption" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.replica_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "replica_bucket_pab" {
  provider                = aws.replica
  bucket                  = aws_s3_bucket.replica_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

#---------------------------------------------------
# IAM Role for S3 Replication
#---------------------------------------------------

resource "aws_iam_role" "replication_role" {
  provider           = aws.primary
  name               = "s3-replication-role-${random_string.suffix.result}"
  assume_role_policy = data.aws_iam_policy_document.replication_assume_role.json
}

data "aws_iam_policy_document" "replication_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["s3.amazonaws.com"]
    }
  }
}

resource "aws_iam_policy" "replication_policy" {
  provider = aws.primary
  name     = "s3-replication-policy-${random_string.suffix.result}"
  policy   = data.aws_iam_policy_document.replication_policy_doc.json
}

data "aws_iam_policy_document" "replication_policy_doc" {
  statement {
    sid    = "ReplicationPermissions"
    effect = "Allow"
    actions = [
      "s3:GetReplicationConfiguration",
      "s3:ListBucket"
    ]
    resources = [aws_s3_bucket.primary_bucket.arn]
  }
  statement {
    sid    = "ObjectReadPermissions"
    effect = "Allow"
    actions = [
      "s3:GetObjectVersion",
      "s3:GetObjectVersionAcl",
      "s3:GetObjectVersionForReplication",
      "s3:GetObjectVersionTagging"
    ]
    resources = ["${aws_s3_bucket.primary_bucket.arn}/*"]
  }
  statement {
    sid    = "ReplicateObjectPermissions"
    effect = "Allow"
    actions = [
      "s3:ReplicateObject",
      "s3:ReplicateDelete",
      "s3:ReplicateTags"
    ]
    resources = ["${aws_s3_bucket.replica_bucket.arn}/*"]
  }
  statement {
    sid    = "KMSDecryptPermission"
    effect = "Allow"
    actions = [
      "kms:Decrypt",
    ]
    resources = [aws_kms_key.primary_bucket_key.arn]
    condition {
      test     = "StringLike"
      variable = "kms:ViaService"
      values   = ["s3.${var.aws_region_primary}.amazonaws.com"]
    }
    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:s3:arn"
      values   = [aws_s3_bucket.primary_bucket.arn]
    }
  }
  statement {
    sid    = "KMSEncryptPermission"
    effect = "Allow"
    actions = [
      "kms:Encrypt"
    ]
    resources = [aws_kms_key.replica_bucket_key.arn]
    condition {
      test     = "StringLike"
      variable = "kms:ViaService"
      values   = ["s3.${var.aws_region_replica}.amazonaws.com"]
    }
    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:s3:arn"
      values   = [aws_s3_bucket.replica_bucket.arn]
    }
  }
}

resource "aws_iam_role_policy_attachment" "replication" {
  provider   = aws.primary
  role       = aws_iam_role.replication_role.name
  policy_arn = aws_iam_policy.replication_policy.arn
}

#---------------------------------------------------
# Main S3 Bucket
#---------------------------------------------------

resource "aws_s3_bucket" "primary_bucket" {
  provider = aws.primary
  bucket   = local.bucket_name
}

resource "aws_s3_bucket_acl" "primary_bucket_acl" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id
  acl      = "private"
}

resource "aws_s3_bucket_public_access_block" "primary_bucket_pab" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.primary_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"

  depends_on = [aws_s3_bucket_policy.log_bucket_policy]
}

resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_encryption" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_replication_configuration" "primary_bucket_replication" {
  provider = aws.primary
  role     = aws_iam_role.replication_role.arn
  bucket   = aws_s3_bucket.primary_bucket.id

  rule {
    id       = "replicate-all"
    priority = 1
    status   = "Enabled"

    delete_marker_replication {
      status = "Enabled"
    }

    filter {} # Empty filter block applies the rule to all objects

    destination {
      bucket        = aws_s3_bucket.replica_bucket.arn
      storage_class = "STANDARD"

      encryption_configuration {
        replica_kms_key_id = aws_kms_key.replica_bucket_key.arn
      }
    }
  }

  depends_on = [
    aws_s3_bucket_versioning.primary_bucket_versioning,
    aws_s3_bucket_versioning.replica_bucket_versioning
  ]
}

#---------------------------------------------------
# Main S3 Bucket Policy (IP Deny + Enforce TLS)
#---------------------------------------------------

resource "aws_s3_bucket_policy" "primary_bucket_policy" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id
  policy   = jsonencode(
    {
      "Version" = "2012-10-17",
      "Id"      = "PrimaryBucketPolicy",
      "Statement" = [
        {
          "Sid"    = "DenySpecificIP",
          "Effect" = "Deny",
          "Principal" = "*",
          "Action" = "s3:*",
          "Resource" = [
            aws_s3_bucket.primary_bucket.arn,
            "${aws_s3_bucket.primary_bucket.arn}/*"
          ],
          "Condition" = {
            "IpAddress" = {
              "aws:SourceIp" = var.denied_ip_address
            }
          }
        },
        {
          "Sid"    = "EnforceSSL",
          "Effect" = "Deny",
          "Principal" = "*",
          "Action" = "s3:*",
          "Resource" = [
            aws_s3_bucket.primary_bucket.arn,
            "${aws_s3_bucket.primary_bucket.arn}/*"
          ],
          "Condition" = {
            "Bool" = {
              "aws:SecureTransport" = "false"
            }
          }
        }
      ]
    }
  )
}
