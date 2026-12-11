terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.1"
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
  length = 3
}

#---------------------------------------------------
# KMS Keys for Encryption
# A restrictive key policy is used, only allowing the root account user.
#---------------------------------------------------

resource "aws_kms_key" "primary" {
  description             = "KMS key for primary region resources"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags = {
    Name = "primary-kms-key"
  }

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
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

resource "aws_kms_key" "replication" {
  provider                = aws.replication_region
  description             = "KMS key for replication region resources"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags = {
    Name = "replication-kms-key"
  }

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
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

#---------------------------------------------------
# IAM Role and Policy for S3 Replication
#---------------------------------------------------

resource "aws_iam_role" "s3_replication" {
  name               = "s3-replication-role-${random_pet.suffix.id}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action = "sts:AssumeRole",
      Effect = "Allow",
      Principal = {
        Service = "s3.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_policy" "s3_replication" {
  name        = "s3-replication-policy-${random_pet.suffix.id}"
  description = "Policy for S3 bucket replication"

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ],
        Resource = [
          aws_s3_bucket.primary_bucket.arn
        ]
      },
      {
        Effect = "Allow",
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ],
        Resource = [
          "${aws_s3_bucket.primary_bucket.arn}/*"
        ]
      },
      {
        Effect = "Allow",
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ],
        Resource = [
          "${aws_s3_bucket.replication_bucket.arn}/*"
        ]
      },
      {
        Effect = "Allow",
        Action = [
          "kms:Decrypt"
        ],
        Resource = [
          aws_kms_key.primary.arn
        ],
        Condition = {
          StringLike = {
            "kms:ViaService" = "s3.${aws_s3_bucket.primary_bucket.region}.amazonaws.com"
            "kms:EncryptionContext:aws:s3:arn" = [
              "${aws_s3_bucket.primary_bucket.arn}/*"
            ]
          }
        }
      },
      {
        Effect = "Allow",
        Action = [
          "kms:Encrypt"
        ],
        Resource = [
          aws_kms_key.replication.arn
        ],
        Condition = {
          StringLike = {
            "kms:ViaService" = "s3.${aws_s3_bucket.replication_bucket.region}.amazonaws.com"
            "kms:EncryptionContext:aws:s3:arn" = [
              "${aws_s3_bucket.replication_bucket.arn}/*"
            ]
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "s3_replication" {
  role       = aws_iam_role.s3_replication.name
  policy_arn = aws_iam_policy.s3_replication.arn
}


#---------------------------------------------------
# S3 Bucket for Storing Access Logs
#---------------------------------------------------

resource "aws_s3_bucket" "log_bucket" {
  bucket = "secure-access-logs-${data.aws_caller_identity.current.account_id}-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_ownership_controls" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.primary.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_policy" "log_bucket" {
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
          "${aws_s3_bucket.log_bucket.arn}/log/*"
        ],
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.primary_bucket.arn
          },
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "DenyIncorrectEncryptionHeader",
        Effect = "Deny",
        Principal = {
          "*" = "*"
        },
        Action = "s3:PutObject",
        Resource = [
          "${aws_s3_bucket.log_bucket.arn}/*"
        ],
        Condition = {
          StringNotEquals = {
            "s3:x-amz-server-side-encryption" = "aws:kms"
          }
        }
      },
      {
        Sid    = "DenyUnEncryptedObjectUploads",
        Effect = "Deny",
        Principal = {
          "*" = "*"
        },
        Action = "s3:PutObject",
        Resource = [
          "${aws_s3_bucket.log_bucket.arn}/*"
        ],
        Condition = {
          Null = {
            "s3:x-amz-server-side-encryption" = "true"
          }
        }
      }
    ]
  })
}

#---------------------------------------------------
# Primary S3 Bucket with Logging and Replication
#---------------------------------------------------

resource "aws_s3_bucket" "primary_bucket" {
  bucket = "secure-primary-bucket-${data.aws_caller_identity.current.account_id}-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_ownership_controls" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "primary_bucket" {
  bucket                  = aws_s3_bucket.primary_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.primary.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "primary_bucket" {
  bucket        = aws_s3_bucket.primary_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_policy" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "DenyIncorrectEncryptionHeader",
        Effect = "Deny",
        Principal = {
          "*" = "*"
        },
        Action = "s3:PutObject",
        Resource = [
          "${aws_s3_bucket.primary_bucket.arn}/*"
        ],
        Condition = {
          StringNotEquals = {
            "s3:x-amz-server-side-encryption" = "aws:kms"
          }
        }
      },
      {
        Sid    = "DenyUnEncryptedObjectUploads",
        Effect = "Deny",
        Principal = {
          "*" = "*"
        },
        Action = "s3:PutObject",
        Resource = [
          "${aws_s3_bucket.primary_bucket.arn}/*"
        ],
        Condition = {
          Null = {
            "s3:x-amz-server-side-encryption" = "true"
          }
        }
      }
    ]
  })
}

#---------------------------------------------------
# S3 Bucket for Cross-Region Replication
#---------------------------------------------------
resource "aws_s3_bucket" "replication_bucket" {
  provider = aws.replication_region
  bucket   = "secure-replication-bucket-${data.aws_caller_identity.current.account_id}-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_ownership_controls" "replication_bucket" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "replication_bucket" {
  provider                = aws.replication_region
  bucket                  = aws_s3_bucket.replication_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication_bucket" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.replication.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "replication_bucket" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_replication_configuration" "primary" {
  depends_on = [
    aws_s3_bucket.primary_bucket,
    aws_s3_bucket.replication_bucket,
    aws_iam_role.s3_replication
  ]
  role   = aws_iam_role.s3_replication.arn
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    id     = "primary-replication-rule"
    status = "Enabled"

    delete_marker_replication {
      status = "Enabled"
    }

    destination {
      bucket        = aws_s3_bucket.replication_bucket.arn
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
