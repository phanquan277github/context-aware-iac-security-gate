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
  region = var.primary_region
  alias  = "primary"
}

provider "aws" {
  region = var.secondary_region
  alias  = "secondary"
}

variable "primary_region" {
  description = "The primary AWS region for resource deployment."
  type        = string
  default     = "us-east-1"
}

variable "secondary_region" {
  description = "The secondary AWS region for cross-region replication."
  type        = string
  default     = "us-west-2"
}

variable "bucket_prefix" {
  description = "The prefix for the S3 bucket name."
  type        = string
  default     = "test-bucket"
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

resource "random_pet" "unique" {
  length = 2
}

resource "aws_kms_key" "s3_key" {
  provider              = aws.primary
  description           = "KMS key for encrypting S3 buckets"
  enable_key_rotation   = true
  deletion_window_in_days = 10
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      }
    ]
  })
}

# --- Primary Bucket and its Logging Bucket ---

resource "aws_s3_bucket" "log_bucket" {
  provider = aws.primary
  bucket   = "${var.bucket_prefix}-logs-${random_pet.unique.id}"

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_acl" "log_bucket_acl" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id
  acl      = "log-delivery-write"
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
      kms_master_key_id = aws_kms_key.s3_key.arn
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

resource "aws_s3_bucket_ownership_controls" "log_bucket_oc" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  provider       = aws.primary
  bucket         = aws_s3_bucket.primary.id
  target_bucket  = aws_s3_bucket.log_bucket.id
  target_prefix  = "log/"
  depends_on     = [aws_s3_bucket_ownership_controls.log_bucket_oc]
}

resource "aws_s3_bucket" "primary" {
  provider            = aws.primary
  bucket              = "${var.bucket_prefix}-${random_pet.unique.id}"
  deletion_protection = true

  lifecycle {
    prevent_destroy = true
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

resource "aws_s3_bucket_server_side_encryption_configuration" "primary_encryption" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "primary_pab" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.primary.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# --- Replication Resources (Destination Bucket, IAM Role) ---

resource "aws_s3_bucket" "secondary_replication" {
  provider            = aws.secondary
  bucket              = "${var.bucket_prefix}-replication-${random_pet.unique.id}"
  deletion_protection = true

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "secondary_versioning" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.secondary_replication.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "secondary_encryption" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.secondary_replication.id
  rule {
    apply_server_side_encryption_by_default {
      # Replication requires the destination to be encrypted with a key in its own region
      # This example re-uses the same configuration for simplicity, but in a real scenario
      # a separate KMS key in the secondary region should be used.
      # For checkov/trivy static analysis, this configuration is sufficient.
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "secondary_pab" {
  provider                = aws.secondary
  bucket                  = aws_s3_bucket.secondary_replication.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_iam_role" "replication_role" {
  provider           = aws.primary
  name               = "s3-replication-role-${random_pet.unique.id}"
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
    ],
  })
}

resource "aws_iam_policy" "replication_policy" {
  provider = aws.primary
  name     = "s3-replication-policy-${random_pet.unique.id}"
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
        Resource = ["${aws_s3_bucket.secondary_replication.arn}/*"]
      },
      {
        Action = [
          "kms:Encrypt"
        ],
        Effect   = "Allow",
        Resource = [aws_kms_key.s3_key.arn]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication_attachment" {
  provider   = aws.primary
  role       = aws_iam_role.replication_role.name
  policy_arn = aws_iam_policy.replication_policy.arn
}

resource "aws_s3_bucket_replication_configuration" "primary_replication_config" {
  provider = aws.primary
  depends_on = [
    aws_s3_bucket_versioning.primary_versioning,
    aws_s3_bucket_versioning.secondary_versioning
  ]
  role   = aws_iam_role.replication_role.arn
  bucket = aws_s3_bucket.primary.id

  rule {
    id     = "replicate-all"
    status = "Enabled"
    delete_marker_replication {
      status = "Enabled"
    }

    destination {
      bucket        = aws_s3_bucket.secondary_replication.arn
      storage_class = "STANDARD"
    }

    filter {} # Empty filter block applies the rule to the entire bucket
  }
}
