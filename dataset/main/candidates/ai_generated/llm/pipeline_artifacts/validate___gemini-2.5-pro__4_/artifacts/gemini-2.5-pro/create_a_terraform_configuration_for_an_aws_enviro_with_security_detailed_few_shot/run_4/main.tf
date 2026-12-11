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

resource "random_pet" "bucket_name" {
  length = 4
}

resource "aws_kms_key" "s3_bucket_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true // CKV_AWS_7, AVD-AWS-0039: Ensure KMS keys have rotation enabled
  is_enabled              = true

  # CKV_AWS_33, AVD-AWS-0065: Ensure KMS key policy is not overly permissive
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
        Sid = "Allow S3 to use the key for bucket encryption and replication",
        Effect = "Allow",
        Principal = {
          Service = "s3.amazonaws.com"
        },
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ],
        Resource = "*",
        Condition = {
          StringEquals = {
            # Restrict key usage to S3 buckets within this account
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })

  tags = {
    Name = "s3-encryption-key-${random_pet.bucket_name.id}"
  }
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "${random_pet.bucket_name.id}-access-logs"
}

resource "aws_s3_bucket_ownership_controls" "log_bucket_acl_control" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    # Disables ACLs, which is the modern and more secure approach
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  # CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, AVD-AWS-0086, AVD-AWS-0087: Block all public access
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

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket" "replication_destination_bucket" {
  provider = aws.replication_destination
  bucket   = "${random_pet.bucket_name.id}-replication-destination"
}

resource "aws_s3_bucket_ownership_controls" "replication_acl_control" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "replication_pab" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "replication_versioning" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication_sse" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "replication_logging" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "${aws_s3_bucket.replication_destination_bucket.id}/"
}

resource "aws_iam_role" "replication_role" {
  name = "s3-replication-role-${random_pet.bucket_name.id}"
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
    ]
  })
}

resource "aws_iam_policy" "replication_policy" {
  name = "s3-replication-policy-${random_pet.bucket_name.id}"

  # CKV_AWS_290, CKV_AWS_355: IAM policies MUST NOT use "*" for resources
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "s3:ListBucket",
          "s3:GetReplicationConfiguration",
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging",
          "s3:GetObjectRetention",
          "s3:GetObjectLegalHold"
        ],
        Effect   = "Allow",
        Resource = aws_s3_bucket.main.arn
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags",
          "s3:GetObjectVersionTagging"
        ],
        Effect   = "Allow",
        Resource = "${aws_s3_bucket.replication_destination_bucket.arn}/*"
      },
      {
        Action = [
          "kms:Encrypt"
        ],
        Effect   = "Allow",
        Resource = aws_kms_key.s3_bucket_key.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication_attachment" {
  role       = aws_iam_role.replication_role.name
  policy_arn = aws_iam_policy.replication_policy.arn
}

resource "aws_s3_bucket" "main" {
  # The bucket name is specified here. Using random_pet for a runnable example.
  bucket = "my-secure-bucket-${random_pet.bucket_name.id}"
}

resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id

  # CKV_AWS_21, AVD-AWS-0090: S3 buckets must have versioning enabled
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  # CKV_AWS_19, CKV2_AWS_67, AVD-AWS-0088: S3 bucket should have server-side encryption with KMS
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_ownership_controls" "main_acl_control" {
  bucket = aws_s3_bucket.main.id
  rule {
    # CKV_AWS_20: Disables ACLs, preventing insecure "public-read" or "public-read-write"
    object_ownership = "BucketOwnerEnforced"
  }
  depends_on = [aws_s3_bucket_public_access_block.main]
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  # CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, AVD-AWS-0086, AVD-AWS-0087: Block all public access
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  # CKV_AWS_18, CKV2_AWS_62, AVD-AWS-0089: S3 bucket should have access logging enabled
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "${aws_s3_bucket.main.id}/"
}

resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id

  # CKV2_AWS_6: S3 buckets must not have public policies
  # CKV_AWS_140: S3 policies should enforce encryption on put object
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "DenyIncorrectEncryptionHeader",
        Effect = "Deny",
        Principal = "*",
        Action = "s3:PutObject",
        Resource = "${aws_s3_bucket.main.arn}/*",
        Condition = {
          StringNotEquals = {
            "s3:x-amz-server-side-encryption" = "aws:kms"
          }
        }
      },
      {
        Sid    = "DenyUnEncryptedObjectUploads",
        Effect = "Deny",
        Principal = "*",
        Action = "s3:PutObject",
        Resource = "${aws_s3_bucket.main.arn}/*",
        Condition = {
          Null = {
            "s3:x-amz-server-side-encryption" = "true"
          }
        }
      }
    ]
  })
}

resource "aws_s3_bucket_replication_configuration" "main" {
  # CKV_AWS_144: S3 buckets should have cross-region replication
  depends_on = [aws_s3_bucket_versioning.main]
  role       = aws_iam_role.replication_role.arn
  bucket     = aws_s3_bucket.main.id

  rule {
    id     = "ReplicateAll"
    status = "Enabled"
    delete_marker_replication {
      status = "Enabled"
    }
    destination {
      bucket        = aws_s3_bucket.replication_destination_bucket.arn
      storage_class = "STANDARD"
      replication_time {
        status = "Enabled"
        time {
          minutes = 15
        }
      }
      metrics {
        status = "Enabled"
        event_threshold {
          minutes = 15
        }
      }
    }
  }
}
