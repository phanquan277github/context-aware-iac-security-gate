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

data "aws_caller_identity" "current" {
  provider = aws.primary
}

resource "random_pet" "suffix" {
  length = 2
}

# KMS Key for primary region bucket encryption
# CKV_AWS_7, AVD-AWS-0039: Ensures key rotation is enabled
# CKV_AWS_33, AVD-AWS-0065: Ensures a restrictive key policy
resource "aws_kms_key" "primary" {
  provider                = aws.primary
  description             = "KMS key for primary S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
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
      {
        Sid    = "Allow S3 Replication Role",
        Effect = "Allow",
        Principal = {
          AWS = aws_iam_role.replication.arn
        },
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ],
        Resource = "*"
      }
    ]
  })
}

# KMS Key for secondary region (replication destination) bucket encryption
resource "aws_kms_key" "secondary" {
  provider                = aws.secondary
  description             = "KMS key for secondary S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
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
      {
        Sid    = "Allow S3 Replication Role",
        Effect = "Allow",
        Principal = {
          AWS = aws_iam_role.replication.arn
        },
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ],
        Resource = "*"
      }
    ]
  })
}

# Bucket for S3 access logs - must also be secure
resource "aws_s3_bucket" "log_bucket" {
  provider = aws.primary
  bucket   = "example-secure-s3-logs-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_public_access_block" "log_bucket" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "log_bucket" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_policy" "log_bucket" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "AllowS3LoggingService",
        Effect    = "Allow",
        Principal = { Service = "logging.s3.amazonaws.com" },
        Action    = "s3:PutObject",
        Resource  = "${aws_s3_bucket.log_bucket.arn}/*",
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          },
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.example_s3_bucket.arn
          }
        }
      }
    ]
  })
}

# S3 Bucket for replication destination in the secondary region
resource "aws_s3_bucket" "destination" {
  provider = aws.secondary
  bucket   = "example-secure-s3-destination-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_public_access_block" "destination" {
  provider                = aws.secondary
  bucket                  = aws_s3_bucket.destination.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "destination" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.destination.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "destination" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.destination.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.secondary.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# IAM Role and Policy for S3 Replication
resource "aws_iam_role" "replication" {
  provider = aws.primary
  name     = "tf-s3-replication-role-${random_pet.suffix.id}"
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
  name     = "tf-s3-replication-policy-${random_pet.suffix.id}"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ],
        Effect   = "Allow",
        Resource = [aws_s3_bucket.example_s3_bucket.arn]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.example_s3_bucket.arn}/*"]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.destination.arn}/*"]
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
          aws_kms_key.primary.arn,
          aws_kms_key.secondary.arn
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

# The main S3 bucket, fully configured for security
resource "aws_s3_bucket" "example_s3_bucket" {
  provider = aws.primary
  bucket   = "example-secure-s3-bucket-${random_pet.suffix.id}"
}

# CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, AVD-AWS-0086, AVD-AWS-0087
# Enforces all public access block settings as required
resource "aws_s3_bucket_public_access_block" "example_s3_bucket" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.example_s3_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_19, CKV2_AWS_67, AVD-AWS-0088: Enforce server-side encryption with KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "example_s3_bucket" {
  provider = aws.primary
  bucket   = aws_s3_bucket.example_s3_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_21, AVD-AWS-0090: Enable versioning for data protection
resource "aws_s3_bucket_versioning" "example_s3_bucket" {
  provider = aws.primary
  bucket   = aws_s3_bucket.example_s3_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_18, CKV2_AWS_62, AVD-AWS-0089: Enable access logging
resource "aws_s3_bucket_logging_configuration" "example_s3_bucket" {
  provider      = aws.primary
  bucket        = aws_s3_bucket.example_s3_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
  depends_on = [
    aws_s3_bucket_policy.log_bucket
  ]
}

# CKV_AWS_144: Enable cross-region replication for disaster recovery
resource "aws_s3_bucket_replication_configuration" "example_s3_bucket" {
  provider = aws.primary
  depends_on = [
    aws_iam_role_policy_attachment.replication,
    aws_s3_bucket_versioning.destination
  ]

  role   = aws_iam_role.replication.arn
  bucket = aws_s3_bucket.example_s3_bucket.id

  rule {
    id     = "ReplicateAll"
    status = "Enabled"

    delete_marker_replication {
      status = "Enabled"
    }

    destination {
      bucket        = aws_s3_bucket.destination.arn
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
