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
    local = {
      source  = "hashicorp/local"
      version = "~> 2.4"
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

variable "bucket_suffix" {
  description = "A suffix to append to bucket names to ensure uniqueness."
  type        = string
  default     = "test"
}

resource "random_pet" "name_prefix" {
  length = 3
}

data "aws_caller_identity" "current" {}
data "aws_canonical_user_id" "current" {}

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "s3-encryption-key"
  }
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3-secure-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

resource "aws_kms_key_policy" "s3_key" {
  key_id = aws_kms_key.s3_key.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-s3-key-policy"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
    ]
  })
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "${random_pet.name_prefix.id}-s3-access-logs-${var.bucket_suffix}"

  tags = {
    Name = "S3 Access Logging Bucket"
  }
}

resource "aws_s3_bucket_acl" "logging_bucket_acl" {
  bucket = aws_s3_bucket.logging_bucket.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_versioning" "logging_bucket_versioning" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket_sse" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "logging_bucket_pab" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "logging_bucket_oc" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "logging_bucket_lc" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    id     = "log-expiration"
    status = "Enabled"
    expiration {
      days = 365
    }
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

resource "aws_iam_role" "replication_role" {
  name = "s3-replication-role-${random_pet.name_prefix.id}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_policy" "replication_policy" {
  name        = "s3-replication-policy-${random_pet.name_prefix.id}"
  description = "Policy for S3 replication"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ]
        Effect   = "Allow"
        Resource = [aws_s3_bucket.cloudgoat_data.arn, aws_s3_bucket.web_data.arn]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ]
        Effect   = "Allow"
        Resource = ["${aws_s3_bucket.cloudgoat_data.arn}/*", "${aws_s3_bucket.web_data.arn}/*"]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ]
        Effect   = "Allow"
        Resource = ["${aws_s3_bucket.cloudgoat_data_replica.arn}/*", "${aws_s3_bucket.web_data_replica.arn}/*"]
      },
      {
        Action = [
          "kms:Decrypt"
        ]
        Effect   = "Allow"
        Resource = [aws_kms_key.s3_key.arn]
        Condition = {
          StringLike = {
            "kms:ViaService" = "s3.${aws_s3_bucket.cloudgoat_data.region}.amazonaws.com"
          }
        }
      },
      {
        Action = [
          "kms:Encrypt"
        ]
        Effect   = "Allow"
        Resource = [aws_kms_key.s3_key.arn]
        Condition = {
          StringLike = {
            "kms:ViaService" = "s3.${aws_s3_bucket.cloudgoat_data_replica.region}.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication" {
  role       = aws_iam_role.replication_role.name
  policy_arn = aws_iam_policy.replication_policy.arn
}

resource "aws_s3_bucket" "cloudgoat_data_replica" {
  provider = aws.replica
  bucket   = "${random_pet.name_prefix.id}-cloudgoat-data-${var.bucket_suffix}-replica"
  tags = {
    Name = "CloudGoat Data Replica Bucket"
  }
}

resource "aws_s3_bucket_versioning" "cloudgoat_data_replica_versioning" {
  provider = aws.replica
  bucket   = aws_s3_bucket.cloudgoat_data_replica.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_replica_sse" {
  provider = aws.replica
  bucket   = aws_s3_bucket.cloudgoat_data_replica.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket        = "${random_pet.name_prefix.id}-cloudgoat-data-${var.bucket_suffix}"
  force_destroy = true
  tags = {
    Name = "CloudGoat Data Bucket"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data_acl" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_oc" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_sse" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "cloudgoat_data_versioning" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_data_pab" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "cloudgoat_data_logging" {
  bucket        = aws_s3_bucket.cloudgoat_data.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/cloudgoat_data/"
}

resource "aws_s3_bucket_replication_configuration" "cloudgoat_data_replication" {
  depends_on = [aws_s3_bucket_versioning.cloudgoat_data_versioning, aws_s3_bucket_versioning.cloudgoat_data_replica_versioning]
  role       = aws_iam_role.replication_role.arn
  bucket     = aws_s3_bucket.cloudgoat_data.id

  rule {
    id = "cross-region-replication-rule"
    status = "Enabled"
    delete_marker_replication {
      status = "Enabled"
    }
    destination {
      bucket        = aws_s3_bucket.cloudgoat_data_replica.arn
      storage_class = "STANDARD"
      encryption_configuration {
        replica_kms_key_id = aws_kms_key.s3_key.arn
      }
    }
  }
}

resource "aws_s3_bucket_policy" "cloudgoat_data_policy" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowSSLRequestsOnly"
        Action = "s3:*"
        Effect = "Deny"
        Resource = [
          aws_s3_bucket.cloudgoat_data.arn,
          "${aws_s3_bucket.cloudgoat_data.arn}/*",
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

resource "aws_s3_bucket" "web_data_replica" {
  provider = aws.replica
  bucket   = "${random_pet.name_prefix.id}-web-data-${var.bucket_suffix}-replica"
  tags = {
    Name = "Web Data Replica Bucket"
  }
}

resource "aws_s3_bucket_versioning" "web_data_replica_versioning" {
  provider = aws.replica
  bucket   = aws_s3_bucket.web_data_replica.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_replica_sse" {
  provider = aws.replica
  bucket   = aws_s3_bucket.web_data_replica.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket        = "${random_pet.name_prefix.id}-web-data-${var.bucket_suffix}"
  force_destroy = true
  tags = {
    Name = "Web Data Bucket"
  }
}

resource "aws_s3_bucket_acl" "web_data_acl" {
  bucket = aws_s3_bucket.web_data.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "web_data_oc" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_sse" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "web_data_versioning" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data_pab" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "web_data_logging" {
  bucket        = aws_s3_bucket.web_data.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/web_data/"
}

resource "aws_s3_bucket_replication_configuration" "web_data_replication" {
  depends_on = [aws_s3_bucket_versioning.web_data_versioning, aws_s3_bucket_versioning.web_data_replica_versioning]
  role       = aws_iam_role.replication_role.arn
  bucket     = aws_s3_bucket.web_data.id

  rule {
    id     = "cross-region-replication-rule"
    status = "Enabled"
    delete_marker_replication {
      status = "Enabled"
    }
    destination {
      bucket        = aws_s3_bucket.web_data_replica.arn
      storage_class = "STANDARD"
      encryption_configuration {
        replica_kms_key_id = aws_kms_key.arn
      }
    }
  }
}

resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowSSLRequestsOnly"
        Action = "s3:*"
        Effect = "Deny"
        Resource = [
          aws_s3_bucket.web_data.arn,
          "${aws_s3_bucket.web_data.arn}/*",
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

resource "local_file" "order_data" {
  content  = "order_id,customer_id,product,quantity,price"
  filename = "${path.module}/order_data2.csv"
}

resource "aws_s3_object" "object_upload" {
  bucket           = aws_s3_bucket.web_data.id
  key              = "order_data2.csv"
  source           = local_file.order_data.filename
  source_hash      = filemd5(local_file.order_data.filename)
  kms_key_id       = aws_kms_key.s3_key.arn
  storage_class    = "STANDARD"
  server_side_encryption = "aws:kms"
  acl              = "private"
  tags = {
    Name = "Order Data CSV"
  }
}
