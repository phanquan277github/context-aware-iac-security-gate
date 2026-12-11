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
  alias  = "primary"
  region = "us-east-1"
}

provider "aws" {
  alias  = "secondary"
  region = "us-west-2"
}

data "aws_caller_identity" "current" {
  provider = aws.primary
}

data "aws_iam_policy_document" "kms_policy" {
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
    sid = "Allow S3 Replication Service"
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
    resources = ["*"] # This has to be "*" for S3 Batch Operations with KMS
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:aws:s3:::mybucket-*"]
    }
  }
}

resource "aws_kms_key" "primary_s3_key" {
  provider                = aws.primary
  description             = "KMS key for primary S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.kms_policy.json
  tags = {
    Name = "primary-s3-kms-key"
  }
}

resource "aws_kms_key" "secondary_s3_key" {
  provider                = aws.secondary
  description             = "KMS key for secondary S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "secondary-s3-kms-key"
  }
}

resource "random_pet" "suffix" {
  length = 2
}

resource "aws_s3_bucket" "logging" {
  provider = aws.primary
  bucket   = "mybucket-logs-${random_pet.suffix.id}"

  tags = {
    Name = "s3-access-logs"
  }
}

resource "aws_s3_bucket_acl" "logging_acl" {
  provider = aws.primary
  bucket   = aws_s3_bucket.logging.id
  acl      = "log-delivery-write"
}

resource "aws_s3_bucket_versioning" "logging_versioning" {
  provider = aws.primary
  bucket   = aws_s3_bucket.logging.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging_sse" {
  provider = aws.primary
  bucket   = aws_s3_bucket.logging.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary_s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "logging_pab" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.logging.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "logging_lifecycle" {
  provider = aws.primary
  bucket   = aws_s3_bucket.logging.id

  rule {
    id     = "log-expiration"
    status = "Enabled"
    expiration {
      days = 90
    }
  }
}

resource "aws_s3_bucket" "replication_destination" {
  provider = aws.secondary
  bucket   = "mybucket-replication-${random_pet.suffix.id}"

  tags = {
    Name = "s3-replication-destination"
  }
}

resource "aws_s3_bucket_versioning" "replication_destination_versioning" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.replication_destination.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_acl" "replication_destination_acl" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.replication_destination.id
  acl      = "private"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication_destination_sse" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.replication_destination.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.secondary_s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "replication_destination_pab" {
  provider                = aws.secondary
  bucket                  = aws_s3_bucket.replication_destination.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

data "aws_iam_policy_document" "replication_policy_doc" {
  provider = aws.primary
  statement {
    actions = [
      "s3:GetReplicationConfiguration",
      "s3:ListBucket"
    ]
    resources = [
      aws_s3_bucket.primary.arn
    ]
  }
  statement {
    actions = [
      "s3:GetObjectVersionForReplication",
      "s3:GetObjectVersionAcl",
      "s3:GetObjectVersionTagging",
      "s3:GetObjectRetention",
      "s3:GetObjectLegalHold"
    ]
    resources = [
      "${aws_s3_bucket.primary.arn}/*"
    ]
  }
  statement {
    actions = [
      "s3:ReplicateObject",
      "s3:ReplicateDelete",
      "s3:ReplicateTags"
    ]
    resources = [
      "${aws_s3_bucket.replication_destination.arn}/*"
    ]
  }
  statement {
    actions = [
      "kms:Encrypt"
    ]
    resources = [
      aws_kms_key.secondary_s3_key.arn
    ]
  }
  statement {
    actions = [
      "kms:Decrypt"
    ]
    resources = [
      aws_kms_key.primary_s3_key.arn
    ]
  }
}

resource "aws_iam_role" "replication_role" {
  provider           = aws.primary
  name               = "s3-replication-role-${random_pet.suffix.id}"
  assume_role_policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": "sts:AssumeRole",
      "Principal": {
        "Service": "s3.amazonaws.com"
      },
      "Effect": "Allow",
      "Sid": ""
    }
  ]
}
POLICY
}

resource "aws_iam_policy" "replication_policy" {
  provider = aws.primary
  name     = "s3-replication-policy-${random_pet.suffix.id}"
  policy   = data.aws_iam_policy_document.replication_policy_doc.json
}

resource "aws_iam_role_policy_attachment" "replication_attachment" {
  provider   = aws.primary
  role       = aws_iam_role.replication_role.name
  policy_arn = aws_iam_policy.replication_policy.arn
}

resource "aws_s3_bucket" "primary" {
  provider = aws.primary
  bucket   = "mybucket-${random_pet.suffix.id}"

  # CKV_AWS_21: Object lock requires versioning. This flag enables it at creation.
  # The aws_s3_bucket_versioning resource then manages it idempotently.
  object_lock_enabled = true

  tags = {
    Name = "primary-secure-bucket"
  }
}

resource "aws_s3_bucket_acl" "primary_acl" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "primary_versioning" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "primary_sse" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary_s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "primary_logging" {
  provider       = aws.primary
  bucket         = aws_s3_bucket.primary.id
  target_bucket  = aws_s3_bucket.logging.id
  target_prefix  = "log/"
  target_grants {
    grantee {
      type = "Group"
      uri  = "http://acs.amazonaws.com/groups/s3/LogDelivery"
    }
    permission = "WRITE"
  }
  depends_on = [aws_s3_bucket_acl.logging_acl]
}

resource "aws_s3_bucket_public_access_block" "primary_pab" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.primary.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "primary_policy" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id
  policy   = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : [
      {
        "Sid" : "AllowSSLRequestsOnly",
        "Action" : "s3:*",
        "Effect" : "Deny",
        "Resource" : [
          aws_s3_bucket.primary.arn,
          "${aws_s3_bucket.primary.arn}/*"
        ],
        "Condition" : {
          "Bool" : {
            "aws:SecureTransport" : "false"
          }
        },
        "Principal" : "*"
      }
    ]
  })
}

resource "aws_s3_bucket_replication_configuration" "primary_replication" {
  provider = aws.primary
  depends_on = [
    aws_s3_bucket_versioning.replication_destination_versioning
  ]
  role   = aws_iam_role.replication_role.arn
  bucket = aws_s3_bucket.primary.id

  rule {
    id = "ReplicateAll"
    filter {
    }
    status = "Enabled"
    destination {
      bucket        = aws_s3_bucket.replication_destination.arn
      storage_class = "STANDARD"

      encryption_configuration {
        replica_kms_key_id = aws_kms_key.secondary_s3_key.arn
      }
    }
    delete_marker_replication {
      status = "Enabled"
    }
  }
}

resource "aws_s3_bucket_object_lock_configuration" "primary_object_lock" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 30
    }
  }

  depends_on = [
    aws_s3_bucket_versioning.primary_versioning
  ]
}
