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
  region = var.primary_aws_region
}

provider "aws" {
  alias  = "replication"
  region = var.replication_aws_region
}

variable "primary_aws_region" {
  description = "The primary AWS region for the main S3 bucket."
  type        = string
  default     = "us-east-1"
}

variable "replication_aws_region" {
  description = "The AWS region for the S3 bucket replication destination."
  type        = string
  default     = "us-west-2"
}

data "aws_caller_identity" "current" {}

resource "random_pet" "unique_suffix" {
  length = 2
}

# --- KMS Keys for Encryption ---

resource "aws_kms_key" "s3_primary_key" {
  description             = "KMS key for primary S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy-for-s3",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      }
    ]
  })
}

resource "aws_kms_key" "s3_replication_key" {
  provider                = aws.replication
  description             = "KMS key for replicated S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy-for-s3-replication",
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
      # Required for S3 Batch Replication
      {
        Sid    = "Allow S3 Replication Service",
        Effect = "Allow",
        Principal = {
          Service = "s3.amazonaws.com"
        },
        Action = [
          "kms:Decrypt",
          "kms:Encrypt"
        ],
        Resource = "*"
      }
    ]
  })
}

# --- IAM Role for Cross-Region Replication ---

resource "aws_iam_role" "s3_replication_role" {
  name = "s3-crr-role-${random_pet.unique_suffix.id}"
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

resource "aws_iam_policy" "s3_replication_policy" {
  name   = "s3-crr-policy-${random_pet.unique_suffix.id}"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ],
        Effect   = "Allow",
        Resource = [aws_s3_bucket.main.arn]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.main.arn}/*"]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.replication.arn}/*"]
      },
      {
        Action = [
          "kms:Encrypt"
        ],
        Effect   = "Allow",
        Resource = [aws_kms_key.s3_replication_key.arn]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "s3_replication_attachment" {
  role       = aws_iam_role.s3_replication_role.name
  policy_arn = aws_iam_policy.s3_replication_policy.arn
}

# --- S3 Bucket for Access Logs ---

resource "aws_s3_bucket" "log_bucket" {
  bucket = "mybucket-logs-${random_pet.unique_suffix.id}"
}

resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_ownership_controls" "log_bucket_oc" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "S3ServerAccessLogsPolicy",
        Effect = "Allow",
        Principal = {
          Service = "logging.s3.amazonaws.com"
        },
        Action = "s3:PutObject",
        Resource = [
          "${aws_s3_bucket.log_bucket.arn}/*"
        ],
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          },
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.main.arn
          }
        }
      }
    ]
  })
}

# --- S3 Bucket for Replication Destination ---

resource "aws_s3_bucket" "replication" {
  provider = aws.replication
  bucket   = "mybucket-replication-${random_pet.unique_suffix.id}"
}

resource "aws_s3_bucket_public_access_block" "replication_pab" {
  provider                = aws.replication
  bucket                  = aws_s3_bucket.replication.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "replication_versioning" {
  provider = aws.replication
  bucket   = aws_s3_bucket.replication.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_ownership_controls" "replication_oc" {
  provider = aws.replication
  bucket   = aws_s3_bucket.replication.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication_sse" {
  provider = aws.replication
  bucket   = aws_s3_bucket.replication.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_replication_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# --- Main S3 Bucket (User Request) ---
# NOTE: S3 bucket names must be globally unique. A random suffix is added to "mybucket" to prevent conflicts.
resource "aws_s3_bucket" "main" {
  bucket = "mybucket-${random_pet.unique_suffix.id}"
}

resource "aws_s3_bucket_public_access_block" "main_pab" {
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "main_versioning" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "main_logging" {
  bucket        = aws_s3_bucket.main.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main_sse" {
  bucket = aws_s3_bucket.main.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_primary_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_replication_configuration" "main_replication" {
  depends_on = [aws_s3_bucket_versioning.main_versioning, aws_iam_role.s3_replication_role]
  role       = aws_iam_role.s3_replication_role.arn
  bucket     = aws_s3_bucket.main.id

  rule {
    id     = "ReplicateAll"
    status = "Enabled"

    destination {
      bucket        = aws_s3_bucket.replication.arn
      storage_class = "STANDARD"
      encryption_configuration {
        replica_kms_key_id = aws_kms_key.s3_replication_key.arn
      }
    }
    # Replicate all objects
    filter {}
  }
}

resource "aws_s3_bucket_ownership_controls" "main_oc" {
  bucket = aws_s3_bucket.main.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "main_acl" {
  depends_on = [aws_s3_bucket_ownership_controls.main_oc, aws_s3_bucket_public_access_block.main_pab]
  bucket     = aws_s3_bucket.main.id
  acl        = "private"
}
