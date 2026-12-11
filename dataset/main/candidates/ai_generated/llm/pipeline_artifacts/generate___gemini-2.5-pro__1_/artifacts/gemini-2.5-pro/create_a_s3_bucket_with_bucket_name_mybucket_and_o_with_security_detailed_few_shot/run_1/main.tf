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

data "aws_caller_identity" "current" {
  provider = aws.primary
}

data "aws_region" "primary" {
  provider = aws.primary
}

data "aws_region" "secondary" {
  provider = aws.secondary
}

resource "random_pet" "this" {
  length = 2
}

# -----------------------------------------------------------------------------
# KMS Keys for Primary and Secondary Regions
# -----------------------------------------------------------------------------
resource "aws_kms_key" "primary" {
  provider              = aws.primary
  description           = "KMS key for primary region S3 buckets"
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
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
    ]
  })
  tags = {
    Name = "s3-primary-kms-key"
  }
}

resource "aws_kms_alias" "primary" {
  provider      = aws.primary
  name          = "alias/s3-primary-key"
  target_key_id = aws_kms_key.primary.key_id
}

resource "aws_kms_key" "secondary" {
  provider              = aws.secondary
  description           = "KMS key for secondary region S3 buckets"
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
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
    ]
  })
  tags = {
    Name = "s3-secondary-kms-key"
  }
}

resource "aws_kms_alias" "secondary" {
  provider      = aws.secondary
  name          = "alias/s3-secondary-key"
  target_key_id = aws_kms_key.secondary.key_id
}

# -----------------------------------------------------------------------------
# S3 Access Logging Buckets for Primary and Secondary Regions
# -----------------------------------------------------------------------------
resource "aws_s3_bucket" "log_bucket_primary" {
  provider = aws.primary
  bucket   = "mybucket-logs-primary-${random_pet.this.id}"
}

resource "aws_s3_bucket_ownership_controls" "log_bucket_primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket_primary.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket_primary.bucket
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "log_bucket_primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket_primary.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket_primary" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.log_bucket_primary.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "log_bucket_primary" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket_primary.id

  rule {
    id     = "log-management"
    status = "Enabled"

    expiration {
      days = 365
    }

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 60
      storage_class = "GLACIER"
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }

    noncurrent_version_transition {
      noncurrent_days = 60
      storage_class   = "GLACIER"
    }
  }
}

resource "aws_s3_bucket" "log_bucket_secondary" {
  provider = aws.secondary
  bucket   = "mybucket-logs-secondary-${random_pet.this.id}"
}

resource "aws_s3_bucket_ownership_controls" "log_bucket_secondary" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.log_bucket_secondary.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_secondary" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.log_bucket_secondary.bucket
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.secondary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "log_bucket_secondary" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.log_bucket_secondary.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket_secondary" {
  provider                = aws.secondary
  bucket                  = aws_s3_bucket.log_bucket_secondary.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "log_bucket_secondary" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.log_bucket_secondary.id

  rule {
    id     = "log-management"
    status = "Enabled"
    expiration {
      days = 365
    }
  }
}

# -----------------------------------------------------------------------------
# Destination Bucket for Replication (Secondary Region)
# -----------------------------------------------------------------------------
resource "aws_s3_bucket" "destination" {
  provider = aws.secondary
  bucket   = "mybucket-destination-${random_pet.this.id}"
}

resource "aws_s3_bucket_versioning" "destination" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.destination.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_ownership_controls" "destination" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.destination.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "destination" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.destination.bucket
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.secondary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "destination" {
  provider                = aws.secondary
  bucket                  = aws_s3_bucket.destination.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "destination" {
  provider = aws.secondary
  bucket   = aws_s3_bucket.destination.id
  target_bucket = aws_s3_bucket.log_bucket_secondary.id
  target_prefix = "log/"
}

# -----------------------------------------------------------------------------
# Primary S3 Bucket with Object Lock (User Request)
# -----------------------------------------------------------------------------
resource "aws_s3_bucket" "this" {
  provider               = aws.primary
  bucket                 = "mybucket-source-${random_pet.this.id}"
  object_lock_enabled    = true
  force_destroy          = false # To protect against accidental deletion
}

resource "aws_s3_bucket_versioning" "this" {
  provider = aws.primary
  bucket   = aws_s3_bucket.this.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_ownership_controls" "this" {
  provider = aws.primary
  bucket   = aws_s3_bucket.this.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.this.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  provider = aws.primary
  bucket   = aws_s3_bucket.this.bucket
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "this" {
  provider = aws.primary
  bucket   = aws_s3_bucket.this.id
  target_bucket = aws_s3_bucket.log_bucket_primary.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_policy" "this" {
  provider = aws.primary
  bucket   = aws_s3_bucket.this.id
  policy = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : [
      {
        "Sid" : "AllowSSLRequestsOnly",
        "Action" : "s3:*",
        "Effect" : "Deny",
        "Resource" : [
          "arn:aws:s3:::${aws_s3_bucket.this.id}",
          "arn:aws:s3:::${aws_s3_bucket.this.id}/*"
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
  depends_on = [aws_s3_bucket_public_access_block.this]
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  provider = aws.primary
  bucket   = aws_s3_bucket.this.id
  rule {
    id     = "default"
    status = "Enabled"

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }
  }
}

# -----------------------------------------------------------------------------
# Object Lock Configuration (User Request)
# -----------------------------------------------------------------------------
resource "aws_s3_bucket_object_lock_configuration" "this" {
  provider = aws.primary
  bucket   = aws_s3_bucket.this.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 30
    }
  }

  depends_on = [aws_s3_bucket_versioning.this]
}

# -----------------------------------------------------------------------------
# IAM and Replication Configuration
# -----------------------------------------------------------------------------
resource "aws_iam_role" "replication" {
  provider           = aws.primary
  name               = "s3-replication-role-${random_pet.this.id}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "s3.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_policy" "replication" {
  provider = aws.primary
  name     = "s3-replication-policy-${random_pet.this.id}"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ],
        Effect   = "Allow",
        Resource = [
          aws_s3_bucket.this.arn
        ]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ],
        Effect   = "Allow",
        Resource = [
          "${aws_s3_bucket.this.arn}/*"
        ]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ],
        Effect   = "Allow",
        Resource = "${aws_s3_bucket.destination.arn}/*"
      },
      {
        Action = [
          "kms:Encrypt"
        ],
        Effect   = "Allow",
        Resource = aws_kms_key.secondary.arn
      },
      {
        Action = [
          "kms:Decrypt"
        ],
        Effect   = "Allow",
        Resource = aws_kms_key.primary.arn,
        Condition = {
          StringLike = {
            "kms:ViaService" = "s3.${data.aws_region.primary.name}.amazonaws.com"
          },
          StringEquals = {
            "kms:EncryptionContext:aws:s3:arn" = "${aws_s3_bucket.this.arn}/*"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication" {
  provider   = aws.primary
  role       = aws_iam_role.replication.name
  policy_arn = aws_iam_policy.replication.arn
}

resource "aws_s3_bucket_replication_configuration" "this" {
  provider = aws.primary
  role     = aws_iam_role.replication.arn
  bucket   = aws_s3_bucket.this.id

  rule {
    id       = "CrossRegionReplicationRule"
    priority = 1
    status   = "Enabled"

    delete_marker_replication {
      status = "Enabled"
    }

    filter {}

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

  depends_on = [
    aws_iam_role_policy_attachment.replication,
    aws_s3_bucket.destination,
    aws_s3_bucket_versioning.this,
    aws_s3_bucket_versioning.destination
  ]
}
