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
  region = "us-east-1"
  alias  = "primary"
}

provider "aws" {
  region = "us-west-2"
  alias  = "secondary"
}

data "aws_caller_identity" "current" {}
data "aws_region" "primary" {
  provider = aws.primary
}
data "aws_region" "secondary" {
  provider = aws.secondary
}

resource "random_pet" "this" {
  length = 4
}

# KMS key for S3 server-side encryption
resource "aws_kms_key" "s3_key" {
  provider            = aws.primary
  description         = "KMS key for secure S3 buckets"
  enable_key_rotation = true
  deletion_window_in_days = 10
  policy              = data.aws_iam_policy_document.s3_key_policy.json
  tags = {
    Name = "s3-kms-key-${random_pet.this.id}"
  }
}

data "aws_iam_policy_document" "s3_key_policy" {
  provider = aws.primary
  statement {
    sid    = "Enable IAM User Permissions"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }
  statement {
    sid    = "Allow S3 to use the key for all buckets"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["s3.amazonaws.com"]
    }
    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey"
    ]
    resources = ["*"]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values = [
        "arn:aws:s3:::${aws_s3_bucket.main.id}",
        "arn:aws:s3:::${aws_s3_bucket.logging.id}",
        "arn:aws:s3:::${aws_s3_bucket.replication.id}"
      ]
    }
  }
}

# IAM role for S3 replication
resource "aws_iam_role" "replication" {
  provider           = aws.primary
  name               = "s3-replication-role-${random_pet.this.id}"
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

resource "aws_iam_policy" "replication" {
  provider = aws.primary
  name     = "s3-replication-policy-${random_pet.this.id}"
  policy   = data.aws_iam_policy_document.replication_policy.json
}

data "aws_iam_policy_document" "replication_policy" {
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
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = [aws_kms_key.s3_key.arn]
    condition {
      test     = "StringLike"
      variable = "kms:ViaService"
      values   = ["s3.${data.aws_region.primary.name}.amazonaws.com"]
    }
    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:s3:arn"
      values   = ["${aws_s3_bucket.main.arn}/*"]
    }
  }
  statement {
    effect    = "Allow"
    actions   = ["kms:Encrypt"]
    resources = [aws_kms_key.s3_key.arn]
    condition {
      test     = "StringLike"
      variable = "kms:ViaService"
      values   = ["s3.${data.aws_region.secondary.name}.amazonaws.com"]
    }
    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:s3:arn"
      values   = ["${aws_s3_bucket.replication.arn}/*"]
    }
  }
}

resource "aws_iam_role_policy_attachment" "replication" {
  provider   = aws.primary
  role       = aws_iam_role.replication.name
  policy_arn = aws_iam_policy.replication.arn
}

# --- PRIMARY REGION RESOURCES ---

# The primary S3 bucket for data
resource "aws_s3_bucket" "main" {
  provider = aws.primary
  bucket   = "secure-main-bucket-${random_pet.this.id}"
}

resource "aws_s3_bucket_acl" "main" {
  provider = aws.primary
  bucket   = aws_s3_bucket.main.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "main" {
  provider = aws.primary
  bucket   = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  provider = aws.primary
  bucket   = aws_s3_bucket.main.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "main" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# The S3 bucket for storing access logs
resource "aws_s3_bucket" "logging" {
  provider = aws.primary
  bucket   = "secure-logging-bucket-${random_pet.this.id}"
}

resource "aws_s3_bucket_acl" "logging" {
  provider = aws.primary
  bucket   = aws_s3_bucket.logging.id
  acl      = "log-delivery-write"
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
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "logging" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.logging.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 bucket logging configuration for the main bucket
resource "aws_s3_bucket_logging" "main" {
  provider = aws.primary
  bucket   = aws_s3_bucket.main.id
  target_bucket = aws_s3_bucket.logging.id
  target_prefix = "log/"
}

# --- SECONDARY REGION RESOURCES ---

# The S3 bucket for cross-region replication
resource "aws_s3_bucket" "replication" {
  provider = aws.secondary
  bucket   = "secure-replication-bucket-${random_pet.this.id}"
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
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "replication" {
  provider                = aws.secondary
  bucket                  = aws_s3_bucket.replication.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}


# S3 bucket replication configuration for the main bucket
resource "aws_s3_bucket_replication_configuration" "main" {
  provider = aws.primary
  depends_on = [aws_iam_role_policy_attachment.replication]
  role     = aws_iam_role.replication.arn
  bucket   = aws_s3_bucket.main.id

  rule {
    id       = "replicate-all"
    status   = "Enabled"
    priority = 1

    delete_marker_replication {
      status = "Enabled"
    }

    filter {
    }

    source_selection_criteria {
      sse_kms_encrypted_objects {
        status = "Enabled"
      }
    }

    destination {
      bucket        = aws_s3_bucket.replication.arn
      storage_class = "STANDARD"
      encryption_configuration {
        replica_kms_key_id = aws_kms_key.s3_key.arn
      }
    }
  }
}
