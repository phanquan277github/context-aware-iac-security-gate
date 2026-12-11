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
  alias  = "replication_region"
  region = "us-west-2"
}

data "aws_caller_identity" "current" {}

resource "random_pet" "suffix" {
  length = 2
}

resource "aws_kms_key" "main" {
  description             = "KMS key for main S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "s3-main-key-${random_pet.suffix.id}"
  }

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
}

resource "aws_kms_key" "replication" {
  provider                = aws.replication_region
  description             = "KMS key for replication S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "s3-replication-key-${random_pet.suffix.id}"
  }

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
}

resource "aws_s3_bucket" "logs" {
  bucket = "secure-s3-access-logs-${random_pet.suffix.id}-${data.aws_caller_identity.current.account_id}"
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
      sse_algorithm = "AES256"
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
  }
}

resource "aws_s3_bucket" "replication" {
  provider = aws.replication_region
  bucket   = "secure-s3-replication-${random_pet.suffix.id}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_acl" "replication" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "replication" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.replication.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "replication" {
  provider                = aws.replication_region
  bucket                  = aws_s3_bucket.replication.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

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
        Resource = [aws_kms_key.main.arn]
      },
      {
        Action = [
          "kms:Decrypt"
        ],
        Effect    = "Allow",
        Resource  = [aws_kms_key.replication.arn],
        Condition = {
          StringLike = {
            "kms:ViaService"                 = "s3.${aws_s3_bucket.replication.region}.amazonaws.com",
            "kms:EncryptionContext:aws:s3:arn" = [
              aws_s3_bucket.replication.arn,
              "${aws_s3_bucket.replication.arn}/*"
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

resource "aws_s3_bucket" "main" {
  bucket = "secure-main-bucket-${random_pet.suffix.id}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_acl" "main" {
  bucket = aws_s3_bucket.main.id
  acl    = "private"
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_replication_configuration" "main" {
  depends_on = [aws_iam_role_policy_attachment.replication]
  role       = aws_iam_role.replication.arn
  bucket     = aws_s3_bucket.main.id

  rule {
    id       = "replicate-all"
    priority = 1
    status   = "Enabled"

    delete_marker_replication {
      status = "Enabled"
    }

    filter {}

    destination {
      bucket        = aws_s3_bucket.replication.arn
      storage_class = "STANDARD"

      encryption_configuration {
        replica_kms_key_id = aws_kms_key.replication.arn
      }
    }

    source_selection_criteria {
      sse_kms_encrypted_objects {
        status = "Enabled"
      }
    }
  }
}
