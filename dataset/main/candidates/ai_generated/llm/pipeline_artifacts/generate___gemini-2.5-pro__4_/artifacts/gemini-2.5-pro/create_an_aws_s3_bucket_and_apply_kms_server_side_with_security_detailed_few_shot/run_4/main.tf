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
  alias  = "replica"
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

resource "random_pet" "bucket_suffix" {
  length = 2
}

# --- Primary Region Resources (us-east-1) ---

resource "aws_kms_key" "primary_s3_key" {
  provider                = aws.primary
  description             = "KMS key for primary S3 bucket SSE"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "s3-primary-key"
  }
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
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

resource "aws_s3_bucket" "log_bucket" {
  provider = aws.primary
  bucket   = "app-logs-${random_pet.bucket_suffix.id}-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name = "s3-log-bucket"
  }
}

resource "aws_s3_bucket_acl" "log_bucket_acl" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  provider = aws.primary
  bucket   = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.primary_s3_key.arn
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

resource "aws_s3_bucket" "primary_bucket" {
  provider = aws.primary
  bucket   = "app-primary-${random_pet.bucket_suffix.id}-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name = "s3-primary-bucket"
  }
}

resource "aws_s3_bucket_acl" "primary_bucket_acl" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_sse" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.primary_s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
  depends_on = [aws_s3_bucket_versioning.primary_bucket_versioning]
}

resource "aws_s3_bucket_public_access_block" "primary_bucket_pab" {
  provider                = aws.primary
  bucket                  = aws_s3_bucket.primary_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  provider       = aws.primary
  bucket         = aws_s3_bucket.primary_bucket.id
  target_bucket  = aws_s3_bucket.log_bucket.id
  target_prefix  = "log/"
  target_grants  = []
  expected_bucket_owner = data.aws_caller_identity.current.account_id
}

# --- Replica Region Resources (us-west-2) ---

resource "aws_kms_key" "replica_s3_key" {
  provider                = aws.replica
  description             = "KMS key for replica S3 bucket SSE"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "s3-replica-key"
  }
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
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

resource "aws_s3_bucket" "replica_bucket" {
  provider = aws.replica
  bucket   = "app-replica-${random_pet.bucket_suffix.id}-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name = "s3-replica-bucket"
  }
}

resource "aws_s3_bucket_acl" "replica_bucket_acl" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_bucket.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "replica_bucket_versioning" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replica_bucket_sse" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.replica_s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
  depends_on = [aws_s3_bucket_versioning.replica_bucket_versioning]
}

resource "aws_s3_bucket_public_access_block" "replica_bucket_pab" {
  provider                = aws.replica
  bucket                  = aws_s3_bucket.replica_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# --- Replication Configuration ---

resource "aws_iam_role" "replication_role" {
  provider           = aws.primary
  name               = "tf-s3-replication-role-${random_pet.bucket_suffix.id}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "s3.amazonaws.com"
        },
        Sid = ""
      }
    ]
  })
}

resource "aws_iam_policy" "replication_policy" {
  provider = aws.primary
  name     = "tf-s3-replication-policy-${random_pet.bucket_suffix.id}"
  policy   = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ],
        Effect   = "Allow",
        Resource = [aws_s3_bucket.primary_bucket.arn]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.primary_bucket.arn}/*"]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.replica_bucket.arn}/*"]
      },
      {
        Action = [
          "kms:Encrypt"
        ],
        Effect   = "Allow",
        Resource = [aws_kms_key.replica_s3_key.arn]
      },
      {
        Action = [
          "kms:Decrypt"
        ],
        Effect   = "Allow",
        Resource = [aws_kms_key.primary_s3_key.arn]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication_attachment" {
  provider   = aws.primary
  role       = aws_iam_role.replication_role.name
  policy_arn = aws_iam_policy.replication_policy.arn
}

resource "aws_s3_bucket_replication_configuration" "replication" {
  provider = aws.primary
  depends_on = [
    aws_s3_bucket_versioning.primary_bucket_versioning,
    aws_s3_bucket_versioning.replica_bucket_versioning
  ]
  role   = aws_iam_role.replication_role.arn
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    id     = "ReplicateAll"
    status = "Enabled"
    priority = 1
    delete_marker_replication {
      status = "Enabled"
    }

    destination {
      bucket        = aws_s3_bucket.replica_bucket.arn
      storage_class = "STANDARD"

      encryption_configuration {
        replica_kms_key_id = aws_kms_key.replica_s3_key.arn
      }
    }

    source_selection_criteria {
      sse_kms_encrypted_objects {
        status = "Enabled"
      }
    }
  }
}
