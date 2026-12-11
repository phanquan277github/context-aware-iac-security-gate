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
  alias  = "replica"
  region = var.replica_aws_region
}

variable "primary_aws_region" {
  description = "The primary AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "replica_aws_region" {
  description = "The replica AWS region for disaster recovery."
  type        = string
  default     = "us-west-2"
}

variable "restricted_ip_address" {
  description = "The specific IP address (CIDR format) to deny access from."
  type        = string
  default     = "192.0.2.1/32"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# --------------------------------------------------------------------------------------------------
# SHARED SECURITY RESOURCES (KMS KEY)
# --------------------------------------------------------------------------------------------------

resource "aws_kms_key" "shared_key" {
  description             = "KMS CMK for S3 and CloudTrail encryption"
  enable_key_rotation     = true # CKV_AWS_1, AVD-AWS-0065
  deletion_window_in_days = 7

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid       = "EnableIAMUserPermissions",
        Effect    = "Allow",
        Principal = { AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root" },
        Action    = "kms:*",
        Resource  = "*"
      },
      {
        Sid       = "AllowCloudTrailToEncryptLogs",
        Effect    = "Allow",
        Principal = { Service = "cloudtrail.amazonaws.com" },
        Action    = "kms:GenerateDataKey*",
        Resource  = "*",
        Condition = {
          StringLike = {
            "kms:EncryptionContext:aws:cloudtrail:arn" = "arn:${data.aws_partition.current.partition}:cloudtrail:*:${data.aws_caller_identity.current.account_id}:trail/${aws_cloudtrail.compliant_trail.name}"
          }
        }
      }
    ]
  })

  tags = {
    Name = "shared-services-cmk"
  }
}

# --------------------------------------------------------------------------------------------------
# CENTRALIZED LOGGING INFRASTRUCTURE
# --------------------------------------------------------------------------------------------------

# A secure S3 bucket to store logs from CloudTrail and S3 Access Logging
resource "aws_s3_bucket" "log_archive_bucket" {
  bucket = "log-archive-bucket-${random_string.suffix.result}"
}

resource "aws_s3_bucket_acl" "log_archive_bucket_acl" {
  bucket = aws_s3_bucket.log_archive_bucket.id
  acl    = "private" # CKV_AWS_20, AVD-AWS-0088
}

resource "aws_s3_bucket_versioning" "log_archive_bucket_versioning" {
  bucket = aws_s3_bucket.log_archive_bucket.id
  versioning_configuration {
    status = "Enabled" # CKV_AWS_144, AVD-AWS-0091
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_archive_bucket_encryption" {
  bucket = aws_s3_bucket.log_archive_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms" # CKV_AWS_19, AVD-AWS-0087
      kms_master_key_id = aws_kms_key.shared_key.arn # CKV_AWS_145, AVD-AWS-0094
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "log_archive_bucket_pab" {
  bucket                  = aws_s3_bucket.log_archive_bucket.id
  block_public_acls       = true # CKV2_AWS_6, AVD-AWS-0093
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "log_archive_bucket_policy" {
  bucket = aws_s3_bucket.log_archive_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "LogArchiveBucketPolicy",
    Statement = [
      {
        Sid       = "AllowS3AccessLogging",
        Effect    = "Allow",
        Principal = { Service = "logging.s3.amazonaws.com" },
        Action    = "s3:PutObject",
        Resource  = "${aws_s3_bucket.log_archive_bucket.arn}/*",
        Condition = {
          StringEquals = { "aws:SourceAccount" = data.aws_caller_identity.current.account_id }
          ArnLike      = { "aws:SourceArn" = "arn:${data.aws_partition.current.partition}:s3:::${aws_s3_bucket.main_bucket.id}" }
        }
      },
      {
        Sid       = "AllowCloudTrailLogging",
        Effect    = "Allow",
        Principal = { Service = "cloudtrail.amazonaws.com" },
        Action    = "s3:PutObject",
        Resource  = "${aws_s3_bucket.log_archive_bucket.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*",
        Condition = { StringEquals = { "s3:x-amz-acl" = "bucket-owner-full-control" } }
      },
      {
        Sid       = "AllowCloudTrailValidation",
        Effect    = "Allow",
        Principal = { Service = "cloudtrail.amazonaws.com" },
        Action    = "s3:GetBucketAcl",
        Resource  = aws_s3_bucket.log_archive_bucket.arn
      },
      {
        Sid       = "EnforceTLS",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource  = ["${aws_s3_bucket.log_archive_bucket.arn}/*", aws_s3_bucket.log_archive_bucket.arn],
        Condition = { Bool = { "aws:SecureTransport" = "false" } } # AVD-AWS-0086
      }
    ]
  })
}

# CloudTrail for API and S3 data event logging
resource "aws_cloudwatch_log_group" "compliant_trail_log_group" {
  name              = "compliant-trail-log-group"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.shared_key.arn # CKV_AWS_158, AVD-AWS-0017
}

resource "aws_cloudtrail" "compliant_trail" {
  name                          = "compliant-multi-region-trail-${random_string.suffix.result}"
  s3_bucket_name                = aws_s3_bucket.log_archive_bucket.id
  is_multi_region_trail         = true # CKV2_AWS_10, AVD-AWS-0014
  enable_log_file_validation    = true # CKV_AWS_36, AVD-AWS-0016
  include_global_service_events = true
  kms_key_id                    = aws_kms_key.shared_key.arn # CKV_AWS_35, AVD-AWS-0015

  cloud_watch_logs_group_arn = "${aws_cloudwatch_log_group.compliant_trail_log_group.arn}:*"
  cloud_watch_logs_role_arn  = aws_iam_role.cloudtrail_to_cloudwatch_role.arn

  # Log all management events
  event_selector {
    read_write_type           = "All"
    include_management_events = true
  }

  # Log all S3 object-level events for the main bucket
  # CKV_AWS_54, CKV_AWS_55
  advanced_event_selector {
    name = "Log S3 Data Events for Main Bucket"
    field_selector {
      field  = "eventCategory"
      equals = ["Data"]
    }
    field_selector {
      field  = "resources.type"
      equals = ["AWS::S3::Object"]
    }
    field_selector {
      field    = "resources.ARN"
      starts_with = ["${aws_s3_bucket.main_bucket.arn}/"]
    }
  }

  depends_on = [aws_s3_bucket_policy.log_archive_bucket_policy]
}

resource "aws_iam_role" "cloudtrail_to_cloudwatch_role" {
  name = "cloudtrail-to-cloudwatch-role-${random_string.suffix.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action    = "sts:AssumeRole",
      Effect    = "Allow",
      Principal = { Service = "cloudtrail.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "cloudtrail_to_cloudwatch_policy" {
  name = "cloudtrail-to-cloudwatch-policy-${random_string.suffix.result}"
  role = aws_iam_role.cloudtrail_to_cloudwatch_role.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action = [
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      Effect   = "Allow",
      Resource = "${aws_cloudwatch_log_group.compliant_trail_log_group.arn}:*"
    }]
  })
}

# --------------------------------------------------------------------------------------------------
# PRIMARY S3 BUCKET ("my_bucket")
# --------------------------------------------------------------------------------------------------

resource "aws_s3_bucket" "main_bucket" {
  bucket = "my-bucket-${random_string.suffix.result}"
}

resource "aws_s3_bucket_acl" "main_bucket_acl" {
  bucket = aws_s3_bucket.main_bucket.id
  acl    = "private"
}

resource "aws_s3_bucket_versioning" "main_bucket_versioning" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket_encryption" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.shared_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "main_bucket_pab" {
  bucket                  = aws_s3_bucket.main_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket        = aws_s3_bucket.main_bucket.id
  target_bucket = aws_s3_bucket.log_archive_bucket.id # CKV_AWS_18, AVD-AWS-0089
  target_prefix = "s3-access-logs/${aws_s3_bucket.main_bucket.id}/"
}

resource "aws_s3_bucket_lifecycle_configuration" "main_bucket_lifecycle" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    id     = "expire-old-versions" # AVD-AWS-0090
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_s3_bucket_policy" "main_bucket_policy" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "MainBucketPolicy",
    Statement = [
      {
        Sid       = "DenyAccessFromSpecificIP",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.main_bucket.arn,
          "${aws_s3_bucket.main_bucket.arn}/*",
        ],
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.restricted_ip_address
          }
        }
      },
      {
        Sid       = "EnforceTLS",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.main_bucket.arn,
          "${aws_s3_bucket.main_bucket.arn}/*",
        ],
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

# --------------------------------------------------------------------------------------------------
# REPLICATION INFRASTRUCTURE FOR DISASTER RECOVERY
# --------------------------------------------------------------------------------------------------

resource "aws_s3_bucket" "replica_bucket" {
  provider = aws.replica
  bucket   = "my-bucket-replica-${random_string.suffix.result}"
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

resource "aws_s3_bucket_server_side_encryption_configuration" "replica_bucket_encryption" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.shared_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "replica_bucket_pab" {
  provider                = aws.replica
  bucket                  = aws_s3_bucket.replica_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_iam_role" "replication_role" {
  name = "s3-replication-role-${random_string.suffix.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action    = "sts:AssumeRole",
      Effect    = "Allow",
      Principal = { Service = "s3.amazonaws.com" }
    }]
  })
}

resource "aws_iam_policy" "replication_policy" {
  name   = "s3-replication-policy-${random_string.suffix.result}"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ],
        Effect   = "Allow",
        Resource = [aws_s3_bucket.main_bucket.arn]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.main_bucket.arn}/*"]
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
          "kms:Encrypt",
          "kms:Decrypt"
        ],
        Effect   = "Allow",
        Resource = [aws_kms_key.shared_key.arn]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication_attachment" {
  role       = aws_iam_role.replication_role.name
  policy_arn = aws_iam_policy.replication_policy.arn
}

resource "aws_s3_bucket_replication_configuration" "main_bucket_replication" {
  depends_on = [
    aws_s3_bucket_versioning.main_bucket_versioning,
    aws_s3_bucket_versioning.replica_bucket_versioning
  ]

  role   = aws_iam_role.replication_role.arn # AVD-AWS-0132
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    id = "ReplicateAll"
    filter {}
    status = "Enabled"

    destination {
      bucket        = aws_s3_bucket.replica_bucket.arn
      storage_class = "STANDARD"
      encryption_configuration {
        replica_kms_key_id = aws_kms_key.shared_key.arn
      }
    }

    delete_marker_replication {
      status = "Enabled"
    }
  }
}
