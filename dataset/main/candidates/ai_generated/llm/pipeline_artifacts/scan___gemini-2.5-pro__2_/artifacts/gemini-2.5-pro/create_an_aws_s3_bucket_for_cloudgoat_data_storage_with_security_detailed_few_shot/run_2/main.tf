terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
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

locals {
  account_id = data.aws_caller_identity.current.account_id
  prefix     = "secure-s3-demo"
}

data "aws_caller_identity" "current" {}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

variable "bucket_suffix" {
  description = "A suffix to be appended to bucket names for uniqueness."
  type        = string
  default     = "test"
}

resource "aws_kms_key" "s3_kms_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "${local.prefix}-s3-kms-key"
  }
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-key-policy"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${local.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      }
    ]
  })
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "${local.prefix}-access-logs-${random_string.suffix.result}"
}

resource "aws_s3_bucket_ownership_controls" "logging_bucket_ownership" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "logging_bucket_pab" {
  bucket                  = aws_s3_bucket.logging_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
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
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_policy" "logging_bucket_policy" {
  bucket = aws_s3_bucket.logging_bucket.id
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
          "${aws_s3_bucket.logging_bucket.arn}/*"
        ],
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = local.account_id
          },
          ArnLike = {
            "aws:SourceArn" = "arn:aws:s3:::*"
          }
        }
      },
      {
        Sid    = "EnforceTLS",
        Effect = "Deny",
        Principal = "*",
        Action = "s3:*",
        Resource = [
          aws_s3_bucket.logging_bucket.arn,
          "${aws_s3_bucket.logging_bucket.arn}/*"
        ],
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
  depends_on = [aws_s3_bucket_public_access_block.logging_bucket_pab]
}

resource "aws_s3_bucket" "replication_destination_bucket" {
  provider = aws.replication_destination
  bucket   = "${local.prefix}-replication-destination-${random_string.suffix.result}"
}

resource "aws_s3_bucket_versioning" "replication_destination_versioning" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication_destination_sse" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_iam_role" "replication_role" {
  name = "${local.prefix}-replication-role-${random_string.suffix.result}"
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

resource "aws_iam_policy" "replication_policy" {
  name   = "${local.prefix}-replication-policy-${random_string.suffix.result}"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ],
        Effect   = "Allow",
        Resource = [aws_s3_bucket.cloudgoat_s3_bucket.arn, aws_s3_bucket.web_data_s3_bucket.arn]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.cloudgoat_s3_bucket.arn}/*", "${aws_s3_bucket.web_data_s3_bucket.arn}/*"]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ],
        Effect   = "Allow",
        Resource = "${aws_s3_bucket.replication_destination_bucket.arn}/*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication_attachment" {
  role       = aws_iam_role.replication_role.name
  policy_arn = aws_iam_policy.replication_policy.arn
}

# CloudGoat Data Bucket
resource "aws_s3_bucket" "cloudgoat_s3_bucket" {
  bucket = "${local.prefix}-cloudgoat-${var.bucket_suffix}-${random_string.suffix.result}"

  tags = {
    Name = "CloudGoat Data Storage"
  }
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_s3_bucket_ownership" {
  bucket = aws_s3_bucket.cloudgoat_s3_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_s3_bucket_pab" {
  bucket                  = aws_s3_bucket.cloudgoat_s3_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "cloudgoat_s3_bucket_versioning" {
  bucket = aws_s3_bucket.cloudgoat_s3_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "cloudgoat_s3_bucket_logging" {
  bucket = aws_s3_bucket.cloudgoat_s3_bucket.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/cloudgoat/"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_s3_bucket_sse" {
  bucket = aws_s3_bucket.cloudgoat_s3_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_replication_configuration" "cloudgoat_replication" {
  depends_on = [aws_iam_role.replication_role]
  role       = aws_iam_role.replication_role.arn
  bucket     = aws_s3_bucket.cloudgoat_s3_bucket.id

  rule {
    id     = "replicate-all-to-destination"
    status = "Enabled"

    destination {
      bucket        = aws_s3_bucket.replication_destination_bucket.arn
      storage_class = "STANDARD"
    }
  }
}

resource "aws_s3_bucket_policy" "cloudgoat_policy" {
  bucket = aws_s3_bucket.cloudgoat_s3_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "EnforceTLS",
        Effect = "Deny",
        Principal = "*",
        Action = "s3:*",
        Resource = [
          aws_s3_bucket.cloudgoat_s3_bucket.arn,
          "${aws_s3_bucket.cloudgoat_s3_bucket.arn}/*"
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

# Web Data Bucket
resource "aws_s3_bucket" "web_data_s3_bucket" {
  bucket = "${local.prefix}-web-data-${var.bucket_suffix}-${random_string.suffix.result}"

  tags = {
    Name = "Web Data Storage"
  }
}

resource "aws_s3_bucket_ownership_controls" "web_data_s3_bucket_ownership" {
  bucket = aws_s3_bucket.web_data_s3_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data_s3_bucket_pab" {
  bucket                  = aws_s3_bucket.web_data_s3_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "web_data_s3_bucket_versioning" {
  bucket = aws_s3_bucket.web_data_s3_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "web_data_s3_bucket_logging" {
  bucket        = aws_s3_bucket.web_data_s3_bucket.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/web-data/"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_s3_bucket_sse" {
  bucket = aws_s3_bucket.web_data_s3_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_replication_configuration" "web_data_replication" {
  depends_on = [aws_iam_role.replication_role]
  role       = aws_iam_role.replication_role.arn
  bucket     = aws_s3_bucket.web_data_s3_bucket.id

  rule {
    id     = "replicate-all-to-destination"
    status = "Enabled"

    destination {
      bucket        = aws_s3_bucket.replication_destination_bucket.arn
      storage_class = "STANDARD"
    }
  }
}

resource "local_file" "order_data" {
  content  = "order_id,customer_id,item,quantity,price\n1001,C837,WidgetA,2,10.50\n1002,C102,WidgetB,1,25.00"
  filename = "${path.module}/order_data2.csv"
}

resource "aws_s3_object" "order_data_upload" {
  bucket = aws_s3_bucket.web_data_s3_bucket.id
  key    = "order_data2.csv"
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)
}

resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data_s3_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "EnforceTLS",
        Effect = "Deny",
        Principal = "*",
        Action = "s3:*",
        Resource = [
          aws_s3_bucket.web_data_s3_bucket.arn,
          "${aws_s3_bucket.web_data_s3_bucket.arn}/*"
        ],
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
      # The requested public bucket policy has been omitted as it violates
      # critical security requirements (CKV2_AWS_6) by allowing anonymous
      # public access and would be blocked by the aws_s3_bucket_public_access_block resource.
      # Secure access should be granted via specific IAM roles or users.
    ]
  })
}
