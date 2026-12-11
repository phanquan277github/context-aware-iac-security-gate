terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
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

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "aws_region" "replica" {
  provider = aws.replica
}

resource "random_pet" "suffix" {
  length = 2
}

# ------------------------------------------------------------------------------
# KMS Keys for Encryption (Primary and Replica Regions)
# ------------------------------------------------------------------------------

resource "aws_kms_key" "primary" {
  description             = "KMS key for primary S3 buckets"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags = {
    Name = "s3-primary-key"
  }
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy-primary",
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

resource "aws_kms_key" "replica" {
  provider                = aws.replica
  description             = "KMS key for replica S3 buckets"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags = {
    Name = "s3-replica-key"
  }
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy-replica",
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

# ------------------------------------------------------------------------------
# IAM Role and Policy for Cross-Region Replication
# ------------------------------------------------------------------------------

resource "aws_iam_role" "replication" {
  name = "tf-s3-replication-role-${random_pet.suffix.id}"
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
  name   = "tf-s3-replication-policy-${random_pet.suffix.id}"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ],
        Effect   = "Allow",
        Resource = [aws_s3_bucket.main.arn, aws_s3_bucket.logs.arn]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.main.arn}/*", "${aws_s3_bucket.logs.arn}/*"]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.main_replica.arn}/*", "${aws_s3_bucket.logs_replica.arn}/*"]
      },
      {
        Action = [
          "kms:Decrypt"
        ],
        Effect = "Allow",
        Condition = {
          StringLike = {
            "kms:ViaService"   = "s3.${data.aws_region.current.name}.amazonaws.com",
            "kms:EncryptionContext:aws:s3:arn" = [
              aws_s3_bucket.main.arn,
              aws_s3_bucket.logs.arn
            ]
          }
        },
        Resource = [
          aws_kms_key.primary.arn
        ]
      },
      {
        Action = [
          "kms:Encrypt"
        ],
        Effect = "Allow",
        Condition = {
          StringLike = {
            "kms:ViaService"   = "s3.${data.aws_region.replica.name}.amazonaws.com",
            "kms:EncryptionContext:aws:s3:arn" = [
              aws_s3_bucket.main_replica.arn,
              aws_s3_bucket.logs_replica.arn
            ]
          }
        },
        Resource = [
          aws_kms_key.replica.arn
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication" {
  role       = aws_iam_role.replication.name
  policy_arn = aws_iam_policy.replication.arn
}


# ------------------------------------------------------------------------------
# Primary S3 Bucket (Source)
# ------------------------------------------------------------------------------

resource "aws_s3_bucket" "main" {
  bucket = "example-main-bucket-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_acl" "main" {
  bucket = aws_s3_bucket.main.id
  acl    = "private"
}

resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_replication_configuration" "main" {
  depends_on = [aws_s3_bucket_versioning.main]
  role       = aws_iam_role.replication.arn
  bucket     = aws_s3_bucket.main.id

  rule {
    id       = "replicate-all"
    priority = 1
    status   = "Enabled"

    delete_marker_replication {
      status = "Enabled"
    }

    destination {
      bucket        = aws_s3_bucket.main_replica.arn
      storage_class = "STANDARD"
      encryption_configuration {
        replica_kms_key_id = aws_kms_key.replica.arn
      }
    }

    source_selection_criteria {
      sse_kms_encrypted_objects {
        status = "Enabled"
      }
    }
  }
}

# ------------------------------------------------------------------------------
# Logging S3 Bucket (Target)
# ------------------------------------------------------------------------------

resource "aws_s3_bucket" "logs" {
  bucket = "example-log-bucket-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_acl" "logs" {
  bucket = aws_s3_bucket.logs.id
  acl    = "private"
}

resource "aws_s3_bucket_versioning" "logs" {
  bucket = aws_s3_bucket.logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "logs" {
  bucket                  = aws_s3_bucket.logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id

  rule {
    id     = "log-expiration"
    status = "Enabled"

    expiration {
      days = 365
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_s3_bucket_policy" "logs" {
  bucket = aws_s3_bucket.logs.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "AllowS3LoggingService",
        Effect = "Allow",
        Principal = {
          Service = "logging.s3.amazonaws.com"
        },
        Action = "s3:PutObject",
        Resource = "${aws_s3_bucket.logs.arn}/log/*",
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.main.arn
          },
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

resource "aws_s3_bucket_replication_configuration" "logs" {
  depends_on = [aws_s3_bucket_versioning.logs]
  role       = aws_iam_role.replication.arn
  bucket     = aws_s3_bucket.logs.id

  rule {
    id       = "replicate-all"
    priority = 1
    status   = "Enabled"

    delete_marker_replication {
      status = "Enabled"
    }

    destination {
      bucket        = aws_s3_bucket.logs_replica.arn
      storage_class = "STANDARD"
      encryption_configuration {
        replica_kms_key_id = aws_kms_key.replica.arn
      }
    }

    source_selection_criteria {
      sse_kms_encrypted_objects {
        status = "Enabled"
      }
    }
  }
}

# ------------------------------------------------------------------------------
# Logging Configuration Resource
# ------------------------------------------------------------------------------

resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"
}

# ------------------------------------------------------------------------------
# Replica Buckets (for Cross-Region Replication)
# ------------------------------------------------------------------------------

resource "aws_s3_bucket" "main_replica" {
  provider = aws.replica
  bucket   = "example-main-bucket-replica-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_acl" "main_replica" {
  provider = aws.replica
  bucket   = aws_s3_bucket.main_replica.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "main_replica" {
  provider = aws.replica
  bucket   = aws_s3_bucket.main_replica.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main_replica" {
  provider = aws.replica
  bucket   = aws_s3_bucket.main_replica.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.replica.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "main_replica" {
  provider                = aws.replica
  bucket                  = aws_s3_bucket.main_replica.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket" "logs_replica" {
  provider = aws.replica
  bucket   = "example-log-bucket-replica-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_acl" "logs_replica" {
  provider = aws.replica
  bucket   = aws_s3_bucket.logs_replica.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "logs_replica" {
  provider = aws.replica
  bucket   = aws_s3_bucket.logs_replica.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logs_replica" {
  provider = aws.replica
  bucket   = aws_s3_bucket.logs_replica.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.replica.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "logs_replica" {
  provider                = aws.replica
  bucket                  = aws_s3_bucket.logs_replica.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
