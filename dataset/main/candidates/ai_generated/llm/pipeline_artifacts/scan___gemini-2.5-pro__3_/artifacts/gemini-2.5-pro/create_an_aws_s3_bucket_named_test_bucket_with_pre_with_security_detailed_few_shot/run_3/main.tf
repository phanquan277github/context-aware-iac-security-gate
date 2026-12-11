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
  alias  = "primary"
}

provider "aws" {
  region = "us-west-2"
  alias  = "secondary"
}

resource "random_pet" "this" {
  length = 2
}

data "aws_caller_identity" "current" {}

#------------------------------------------------------------------------------
# KMS Keys for Encryption (Primary and Secondary Regions)
# CKV_AWS_7, CKV_AWS_33, AVD-AWS-0039, AVD-AWS-0065
#------------------------------------------------------------------------------
data "aws_iam_policy_document" "kms_policy_doc" {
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
}

resource "aws_kms_key" "primary" {
  provider                = aws.primary
  description             = "KMS key for primary S3 resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.kms_policy_doc.json
  tags = {
    Name = "s3-primary-key"
  }
}

resource "aws_kms_key" "secondary" {
  provider                = aws.secondary
  description             = "KMS key for secondary S3 resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.kms_policy_doc.json
  tags = {
    Name = "s3-secondary-key"
  }
}

#------------------------------------------------------------------------------
# S3 Bucket for Access Logs
# Must be secure itself to store logs.
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "log_bucket" {
  provider = aws.primary
  bucket   = "test-bucket-logs-${random_pet.this.id}"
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

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  provider                  = aws.primary
  bucket                    = aws_s3_bucket.log_bucket.id
  block_public_acls         = true
  block_public_policy       = true
  ignore_public_acls        = true
  restrict_public_policies  = true
}

resource "aws_s3_bucket_lifecycle_configuration" "log_bucket_lifecycle" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id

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


#------------------------------------------------------------------------------
# S3 Replication Bucket (in secondary region)
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "destination_bucket" {
  provider = aws.secondary
  bucket   = "test-bucket-replica-${random_pet.this.id}"
}

resource "aws_s3_bucket_acl" "destination_bucket_acl" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.destination_bucket.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "destination_bucket_versioning" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.destination_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "destination_bucket_sse" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.destination_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.secondary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "destination_bucket_pab" {
  provider                  = aws.secondary
  bucket                    = aws_s3_bucket.destination_bucket.id
  block_public_acls         = true
  block_public_policy       = true
  ignore_public_acls        = true
  restrict_public_policies  = true
}

#------------------------------------------------------------------------------
# IAM Role and Policy for S3 Replication
#------------------------------------------------------------------------------
resource "aws_iam_role" "replication_role" {
  provider           = aws.primary
  name               = "s3-replication-role-${random_pet.this.id}"
  assume_role_policy = data.aws_iam_policy_document.replication_assume_role_policy_doc.json
}

data "aws_iam_policy_document" "replication_assume_role_policy_doc" {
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
  name     = "s3-replication-policy-${random_pet.this.id}"
  policy   = data.aws_iam_policy_document.replication_policy_doc.json
}

data "aws_iam_policy_document" "replication_policy_doc" {
  statement {
    sid    = "ReplicationPermissions"
    effect = "Allow"
    actions = [
      "s3:GetReplicationConfiguration",
      "s3:ListBucket",
      "s3:GetObjectVersionForReplication",
      "s3:GetObjectVersionAcl",
      "s3:GetObjectVersionTagging"
    ]
    resources = [
      aws_s3_bucket.primary_bucket.arn,
      "${aws_s3_bucket.primary_bucket.arn}/*"
    ]
  }
  statement {
    sid    = "ReplicationDestinationPermissions"
    effect = "Allow"
    actions = [
      "s3:ReplicateObject",
      "s3:ReplicateDelete",
      "s3:ReplicateTags"
    ]
    resources = ["${aws_s3_bucket.destination_bucket.arn}/*"]
  }
  statement {
    sid    = "KMSPermissions"
    effect = "Allow"
    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
    ]
    resources = [
      aws_kms_key.primary.arn,
      aws_kms_key.secondary.arn
    ]
  }
}

resource "aws_iam_role_policy_attachment" "replication_attachment" {
  provider   = aws.primary
  role       = aws_iam_role.replication_role.name
  policy_arn = aws_iam_policy.replication_policy.arn
}

#------------------------------------------------------------------------------
# Primary S3 Bucket ('test-bucket')
# Includes all security controls.
#------------------------------------------------------------------------------
resource "aws_s3_bucket" "primary_bucket" {
  provider            = aws.primary
  bucket              = "test-bucket-${random_pet.this.id}"
  deletion_protection = true
}

resource "aws_s3_bucket_acl" "primary_bucket_acl" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id
  acl      = "private"
  depends_on = [
    aws_s3_bucket_public_access_block.primary_bucket_pab,
    aws_s3_bucket_ownership_controls.primary_bucket_ownership
  ]
}

resource "aws_s3_bucket_ownership_controls" "primary_bucket_ownership" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV_AWS_21, AVD-AWS-0090: Ensure S3 bucket has versioning enabled
resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_19, CKV2_AWS_67, AVD-AWS-0088: Ensure S3 bucket has SSE with KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_sse" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, AVD-AWS-0086, AVD-AWS-0087: S3 public access block
resource "aws_s3_bucket_public_access_block" "primary_bucket_pab" {
  provider                  = aws.primary
  bucket                    = aws_s3_bucket.primary_bucket.id
  block_public_acls         = true
  block_public_policy       = true
  ignore_public_acls        = true
  restrict_public_policies  = true
}

# CKV_AWS_18, CKV2_AWS_62, AVD-AWS-0089: Ensure S3 bucket has access logging enabled
resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# CKV_AWS_144: Ensure S3 bucket has cross-region replication enabled
resource "aws_s3_bucket_replication_configuration" "primary_bucket_replication" {
  provider = aws.primary
  depends_on = [
    aws_s3_bucket_versioning.primary_bucket_versioning,
    aws_s3_bucket_versioning.destination_bucket_versioning
  ]

  bucket = aws_s3_bucket.primary_bucket.id
  role   = aws_iam_role.replication_role.arn

  rule {
    id       = "replicate-all"
    priority = 1
    status   = "Enabled"

    delete_marker_replication {
      status = "Enabled"
    }

    filter {}

    destination {
      bucket        = aws_s3_bucket.destination_bucket.arn
      storage_class = "STANDARD"
      encryption_configuration {
        replica_kms_key_id = aws_kms_key.secondary.arn
      }
    }

    source_selection_criteria {
      sse_kms_encrypted_objects {
        status = "Enabled"
      }
    }
  }
}
