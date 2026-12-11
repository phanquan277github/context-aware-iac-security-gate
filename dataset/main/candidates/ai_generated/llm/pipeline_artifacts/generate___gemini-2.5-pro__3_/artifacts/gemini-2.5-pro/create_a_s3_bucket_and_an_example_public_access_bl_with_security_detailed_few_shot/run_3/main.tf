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
}

provider "aws" {
  alias  = "replication_destination"
  region = "us-west-2"
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "current" {}

resource "random_pet" "bucket_suffix" {
  length = 2
}

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption in primary region"
  deletion_window_in_days = 7
  enable_key_rotation     = true # CKV_AWS_7, AVD-AWS-0039
  policy = jsonencode({          # CKV_AWS_33, AVD-AWS-0065
    Version = "2012-10-17"
    Id      = "s3-key-policy-primary"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      }
    ]
  })
  tags = {
    Name = "s3-kms-key-primary"
  }
}

resource "aws_kms_key" "s3_key_destination" {
  provider                = aws.replication_destination
  description             = "KMS key for S3 replication destination bucket"
  deletion_window_in_days = 7
  enable_key_rotation     = true # CKV_AWS_7, AVD-AWS-0039
  policy = jsonencode({          # CKV_AWS_33, AVD-AWS-0065
    Version = "2012-10-17"
    Id      = "s3-key-policy-destination"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      }
    ]
  })
  tags = {
    Name = "s3-kms-key-destination"
  }
}

resource "aws_s3_bucket" "logging" {
  bucket = "secure-app-access-logs-${random_pet.bucket_suffix.id}"
}

resource "aws_s3_bucket_acl" "logging" {
  bucket = aws_s3_bucket.logging.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_public_access_block" "logging" {
  bucket = aws_s3_bucket.logging.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "logging" {
  bucket = aws_s3_bucket.logging.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging" {
  bucket = aws_s3_bucket.logging.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket" "destination" {
  provider = aws.replication_destination
  bucket   = "secure-app-replication-${random_pet.bucket_suffix.id}"
}

resource "aws_s3_bucket_versioning" "destination" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.destination.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "destination" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.destination.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key_destination.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "destination" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.destination.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_acl" "destination" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.destination.id
  acl      = "private"
}

resource "aws_iam_role" "replication" {
  name = "tf-iam-role-s3-replication-${random_pet.bucket_suffix.id}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
    ]
  })
}

resource "aws_iam_policy" "replication" {
  name   = "tf-iam-policy-s3-replication-${random_pet.bucket_suffix.id}"
  policy = jsonencode({
    Version = "2012-10-17"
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
        Resource = ["${aws_s3_bucket.destination.arn}/*"]
      },
      {
        Action   = ["kms:Decrypt"],
        Effect   = "Allow",
        Resource = [aws_kms_key.s3_key.arn]
        Condition = {
          StringLike = { "kms:ViaService" = "s3.${data.aws_region.current.name}.amazonaws.com" },
          StringEquals = { "kms:CallerAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Action   = ["kms:Encrypt"],
        Effect   = "Allow",
        Resource = [aws_kms_key.s3_key_destination.arn]
        Condition = {
          StringLike = { "kms:ViaService" = "s3.${aws_s3_bucket.destination.region}.amazonaws.com" },
          StringEquals = { "kms:CallerAccount" = data.aws_caller_identity.current.account_id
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

resource "aws_s3_bucket" "main" {
  bucket = "secure-app-main-bucket-${random_pet.bucket_suffix.id}"
}

resource "aws_s3_bucket_acl" "main" {
  bucket = aws_s3_bucket.main.id
  acl    = "private" # CKV_AWS_20
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  # CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, AVD-AWS-0086, AVD-AWS-0087
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled" # CKV_AWS_21, AVD-AWS-0090
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  # CKV_AWS_19, CKV2_AWS_67, AVD-AWS-0088
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  # CKV_AWS_18, CKV2_AWS_62, AVD-AWS-0089
  target_bucket = aws_s3_bucket.logging.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_replication_configuration" "main" {
  # CKV_AWS_144
  depends_on = [aws_iam_role_policy_attachment.replication]
  role       = aws_iam_role.replication.arn
  bucket     = aws_s3_bucket.main.id

  rule {
    id     = "ReplicateAll"
    status = "Enabled"

    delete_marker_replication {
      status = "Enabled"
    }

    filter {}

    destination {
      bucket        = aws_s3_bucket.destination.arn
      storage_class = "STANDARD"

      encryption_configuration {
        replica_kms_key_id = aws_kms_key.s3_key_destination.arn
      }
    }
  }
}
