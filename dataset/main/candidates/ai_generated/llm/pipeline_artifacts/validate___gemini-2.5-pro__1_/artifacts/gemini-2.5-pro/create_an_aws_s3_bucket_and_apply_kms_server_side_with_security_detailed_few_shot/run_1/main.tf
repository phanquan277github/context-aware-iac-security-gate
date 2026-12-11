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
  region = var.primary_aws_region
}

provider "aws" {
  alias  = "replication_destination"
  region = var.secondary_aws_region
}

variable "primary_aws_region" {
  description = "The primary AWS region for the S3 bucket and related resources."
  type        = string
  default     = "us-east-1"
}

variable "secondary_aws_region" {
  description = "The secondary AWS region for the S3 replication bucket."
  type        = string
  default     = "us-west-2"
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "primary" {}

data "aws_region" "secondary" {
  provider = aws.replication_destination
}

resource "random_pet" "bucket_suffix" {
  length = 3
}

#---------------------------------------------------
# KMS Keys for Encryption
#---------------------------------------------------

resource "aws_kms_key" "primary" {
  description             = "KMS key for primary S3 bucket and resources in ${data.aws_region.primary.name}"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy                  = <<POLICY
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "Enable IAM User Permissions",
            "Effect": "Allow",
            "Principal": {
                "AWS": "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
            },
            "Action": "kms:*",
            "Resource": "*"
        }
    ]
}
POLICY
}

resource "aws_kms_key" "secondary" {
  provider                = aws.replication_destination
  description             = "KMS key for replicated S3 bucket in ${data.aws_region.secondary.name}"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy                  = <<POLICY
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "Enable IAM User Permissions",
            "Effect": "Allow",
            "Principal": {
                "AWS": "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
            },
            "Action": "kms:*",
            "Resource": "*"
        }
    ]
}
POLICY
}

#---------------------------------------------------
# Secure Logging Bucket
#---------------------------------------------------

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "secure-s3-access-logs-${data.aws_caller_identity.current.account_id}-${random_pet.bucket_suffix.id}"
}

resource "aws_s3_bucket_ownership_controls" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket                  = aws_s3_bucket.logging_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    id     = "log-expiration"
    status = "Enabled"
    expiration {
      days = 90
    }
  }
}

#---------------------------------------------------
# Secure Replication Destination Bucket
#---------------------------------------------------

resource "aws_s3_bucket" "replication_destination" {
  provider = aws.replication_destination
  bucket   = "secure-s3-replication-destination-${data.aws_caller_identity.current.account_id}-${random_pet.bucket_suffix.id}"
}

resource "aws_s3_bucket_ownership_controls" "replication_destination" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "replication_destination" {
  provider                = aws.replication_destination
  bucket                  = aws_s3_bucket.replication_destination.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "replication_destination" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication_destination" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.secondary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}


#---------------------------------------------------
# IAM Role and Policy for S3 Replication
#---------------------------------------------------

resource "aws_iam_role" "replication" {
  name = "s3-replication-role-${random_pet.bucket_suffix.id}"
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

resource "aws_iam_policy" "replication" {
  name   = "s3-replication-policy-${random_pet.bucket_suffix.id}"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ]
        Effect   = "Allow"
        Resource = [aws_s3_bucket.primary.arn]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ]
        Effect   = "Allow"
        Resource = ["${aws_s3_bucket.primary.arn}/*"]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ]
        Effect   = "Allow"
        Resource = ["${aws_s3_bucket.replication_destination.arn}/*"]
      },
      {
        Action = [
          "kms:Decrypt"
        ]
        Effect   = "Allow"
        Resource = [aws_kms_key.primary.arn]
        Condition = {
          StringLike = {
            "kms:ViaService" = "s3.${data.aws_region.primary.name}.amazonaws.com"
            "kms:EncryptionContext:aws:s3:arn" = [
              aws_s3_bucket.primary.arn,
              "${aws_s3_bucket.primary.arn}/*"
            ]
          }
        }
      },
      {
        Action = [
          "kms:Encrypt"
        ]
        Effect   = "Allow"
        Resource = [aws_kms_key.secondary.arn]
        Condition = {
          StringLike = {
            "kms:ViaService" = "s3.${data.aws_region.secondary.name}.amazonaws.com"
            "kms:EncryptionContext:aws:s3:arn" = [
              aws_s3_bucket.replication_destination.arn,
              "${aws_s3_bucket.replication_destination.arn}/*"
            ]
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication" {
  role       = aws_iam_role.replication.name
  policy_arn = aws_iam_policy.replication.arn
}

#---------------------------------------------------
# Primary, Fully Secure S3 Bucket
#---------------------------------------------------

resource "aws_s3_bucket" "primary" {
  bucket = "secure-primary-bucket-${data.aws_caller_identity.current.account_id}-${random_pet.bucket_suffix.id}"
}

resource "aws_s3_bucket_ownership_controls" "primary" {
  bucket = aws_s3_bucket.primary.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
  depends_on = [aws_s3_bucket_public_access_block.primary]
}

resource "aws_s3_bucket_public_access_block" "primary" {
  bucket                  = aws_s3_bucket.primary.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "primary" {
  bucket = aws_s3_bucket.primary.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "primary" {
  bucket = aws_s3_bucket.primary.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "primary" {
  bucket = aws_s3_bucket.primary.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_policy" "primary" {
  bucket = aws_s3_bucket.primary.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Action    = "s3:*"
        Effect    = "Deny"
        Resource = [
          aws_s3_bucket.primary.arn,
          "${aws_s3_bucket.primary.arn}/*"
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

resource "aws_s3_bucket_replication_configuration" "primary" {
  depends_on = [aws_s3_bucket_versioning.primary]
  role       = aws_iam_role.replication.arn
  bucket     = aws_s3_bucket.primary.id

  rule {
    id       = "replicate-all"
    priority = 1
    status   = "Enabled"
    delete_marker_replication {
      status = "Enabled"
    }
    destination {
      bucket        = aws_s3_bucket.replication_destination.arn
      storage_class = "STANDARD"
      encryption_configuration {
        replica_kms_key_id = aws_kms_key.secondary.arn
      }
    }
    filter {
    }
  }
}
