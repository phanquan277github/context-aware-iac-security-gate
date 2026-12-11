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
}

provider "aws" {
  alias  = "replica"
  region = "us-west-2"
}

# Use random_pet to ensure bucket names are unique, avoiding failures on apply.
# Hardcoding bucket names like "mybucket" is not recommended in production as they are globally unique.
resource "random_pet" "suffix" {
  length    = 2
  separator = "-"
}

# KMS Key for the primary region resources (source and log buckets)
resource "aws_kms_key" "primary" {
  description             = "KMS key for primary S3 buckets in us-east-1"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "s3-primary-key"
  }
}

# KMS Key for the replica region resources (destination bucket)
resource "aws_kms_key" "replica" {
  provider                = aws.replica
  description             = "KMS key for replica S3 bucket in us-west-2"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "s3-replica-key"
  }
}

# --- S3 Access Logging Bucket ---
# A separate, secure bucket to store access logs.

resource "aws_s3_bucket" "log_bucket" {
  bucket = "mybucket-logs-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_acl" "log_bucket_acl" {
  bucket = aws_s3_bucket.log_bucket.id
  acl    = "private"
}

resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.log_bucket.arn,
          "${aws_s3_bucket.log_bucket.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
    ]
  })
}

# --- S3 Replication Destination Bucket ---
# A secure bucket in a different region to act as a replication target.

resource "aws_s3_bucket" "destination" {
  provider = aws.replica
  bucket   = "mybucket-replica-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_acl" "destination_acl" {
  provider = aws.replica
  bucket   = aws_s3_bucket.destination.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "destination_versioning" {
  provider = aws.replica
  bucket   = aws_s3_bucket.destination.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "destination_sse" {
  provider = aws.replica
  bucket   = aws_s3_bucket.destination.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.replica.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "destination_pab" {
  provider = aws.replica
  bucket   = aws_s3_bucket.destination.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "destination_policy" {
  provider = aws.replica
  bucket   = aws_s3_bucket.destination.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.destination.arn,
          "${aws_s3_bucket.destination.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
    ]
  })
}

# --- IAM Role and Policy for S3 Replication ---

data "aws_iam_policy_document" "s3_replication_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["s3.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "s3_replication_role" {
  name               = "s3-replication-role-${random_pet.suffix.id}"
  assume_role_policy = data.aws_iam_policy_document.s3_replication_assume_role.json
}

data "aws_iam_policy_document" "s3_replication_policy" {
  statement {
    actions = [
      "s3:GetReplicationConfiguration",
      "s3:ListBucket",
    ]
    resources = [aws_s3_bucket.source.arn]
  }
  statement {
    actions = [
      "s3:GetObjectVersionForReplication",
      "s3:GetObjectVersionAcl",
      "s3:GetObjectVersionTagging",
    ]
    resources = ["${aws_s3_bucket.source.arn}/*"]
  }
  statement {
    actions = [
      "s3:ReplicateObject",
      "s3:ReplicateDelete",
      "s3:ReplicateTags",
    ]
    resources = ["${aws_s3_bucket.destination.arn}/*"]
  }
}

resource "aws_iam_policy" "s3_replication" {
  name   = "s3-replication-policy-${random_pet.suffix.id}"
  policy = data.aws_iam_policy_document.s3_replication_policy.json
}

resource "aws_iam_role_policy_attachment" "s3_replication_attachment" {
  role       = aws_iam_role.s3_replication_role.name
  policy_arn = aws_iam_policy.s3_replication.arn
}


# --- Primary S3 Bucket ("mybucket") ---
# This is the main bucket requested by the user, with all security controls applied.

resource "aws_s3_bucket" "source" {
  bucket              = "mybucket-${random_pet.suffix.id}"
  object_lock_enabled = true
}

resource "aws_s3_bucket_acl" "source_acl" {
  bucket = aws_s3_bucket.source.id
  acl    = "private"
}

resource "aws_s3_bucket_public_access_block" "source_pab" {
  bucket = aws_s3_bucket.source.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "source_versioning" {
  bucket = aws_s3_bucket.source.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "source_sse" {
  bucket = aws_s3_bucket.source.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "source_logging" {
  bucket = aws_s3_bucket.source.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_replication_configuration" "source_replication" {
  depends_on = [aws_s3_bucket_versioning.source_versioning]
  role       = aws_iam_role.s3_replication_role.arn
  bucket     = aws_s3_bucket.source.id

  rule {
    id     = "replicate-all"
    status = "Enabled"
    filter {}

    destination {
      bucket        = aws_s3_bucket.destination.arn
      storage_class = "STANDARD"
    }
    delete_marker_replication {
      status = "Enabled"
    }
  }
}

resource "aws_s3_bucket_policy" "source_policy" {
  bucket = aws_s3_bucket.source.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.source.arn,
          "${aws_s3_bucket.source.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
    ]
  })
}

# --- S3 Object Lock Configuration (as requested) ---

resource "aws_s3_bucket_object_lock_configuration" "source_object_lock" {
  bucket = aws_s3_bucket.source.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 30
    }
  }

  depends_on = [
    aws_s3_bucket_versioning.source_versioning
  ]
}
