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

# Provider for cross-region replication destination
# NOTE: For a real deployment, this should be a different region than the primary.
provider "aws" {
  alias  = "replication_destination"
  region = "us-west-2"
}

variable "bucket_suffix" {
  description = "A suffix to append to bucket names for identification."
  type        = "string"
  default     = "test"
}

resource "random_pet" "bucket_prefix" {
  length = 3
}

# A secure KMS key for encrypting all resources
resource "aws_kms_key" "s3_kms_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 10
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

data "aws_caller_identity" "current" {}
data "aws_canonical_user_id" "current" {}

# S3 bucket for storing access logs from other buckets
resource "aws_s3_bucket" "s3_access_logs" {
  bucket = "${random_pet.bucket_prefix.id}-s3-access-logs-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_ownership_controls" "s3_access_logs" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "s3_access_logs" {
  depends_on = [aws_s3_bucket_ownership_controls.s3_access_logs]
  bucket     = aws_s3_bucket.s3_access_logs.id
  acl        = "log-delivery-write"
}

resource "aws_s3_bucket_public_access_block" "s3_access_logs" {
  bucket                  = aws_s3_bucket.s3_access_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "s3_access_logs" {
  bucket = aws_s3_bucket.s3_access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "s3_access_logs" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# Destination bucket for cross-region replication
resource "aws_s3_bucket" "replication_destination" {
  provider = aws.replication_destination
  bucket   = "${random_pet.bucket_prefix.id}-replication-destination-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_versioning" "replication_destination" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication_destination" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "replication_destination" {
  provider                = aws.replication_destination
  bucket                  = aws_s3_bucket.replication_destination.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "replication_destination" {
  provider = aws.replication_destination
  bucket   = aws_s3_bucket.replication_destination.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# IAM Role for S3 Replication
resource "aws_iam_role" "s3_replication" {
  name = "s3-replication-role-${random_pet.bucket_prefix.id}"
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

resource "aws_iam_policy" "s3_replication" {
  name   = "s3-replication-policy-${random_pet.bucket_prefix.id}"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ],
        Effect   = "Allow",
        Resource = [aws_s3_bucket.cloudgoat_data.arn, aws_s3_bucket.web_data.arn]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ],
        Effect   = "Allow",
        Resource = ["${aws_s3_bucket.cloudgoat_data.arn}/*", "${aws_s3_bucket.web_data.arn}/*"]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ],
        Effect   = "Allow",
        Resource = "${aws_s3_bucket.replication_destination.arn}/*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "s3_replication" {
  role       = aws_iam_role.s3_replication.name
  policy_arn = aws_iam_policy.s3_replication.arn
}

## S3 BUCKET FOR CLOUDGOAT DATA STORAGE ##
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "${random_pet.bucket_prefix.id}-cloudgoat-data-${var.bucket_suffix}"
}

resource "aws_s3_bucket_acl" "cloudgoat_data" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data]
  bucket     = aws_s3_bucket.cloudgoat_data.id
  acl        = "private"
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_data" {
  bucket                  = aws_s3_bucket.cloudgoat_data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  target_bucket = aws_s3_bucket.s3_access_logs.id
  target_prefix = "log/cloudgoat/"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_replication_configuration" "cloudgoat_data" {
  depends_on = [aws_s3_bucket_versioning.cloudgoat_data]
  role       = aws_iam_role.s3_replication.arn
  bucket     = aws_s3_bucket.cloudgoat_data.id

  rule {
    id = "replicate-all-to-destination"
    status = "Enabled"
    delete_marker_replication {
      status = "Enabled"
    }
    destination {
      bucket        = aws_s3_bucket.replication_destination.arn
      storage_class = "STANDARD"
    }
  }
}

## S3 BUCKET FOR WEB DATA STORAGE ##
resource "aws_s3_bucket" "web_data" {
  bucket = "${random_pet.bucket_prefix.id}-web-data-${var.bucket_suffix}"
}

resource "aws_s3_bucket_acl" "web_data" {
  depends_on = [aws_s3_bucket_ownership_controls.web_data]
  bucket     = aws_s3_bucket.web_data.id
  acl        = "private"
}

resource "aws_s3_bucket_ownership_controls" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket                  = aws_s3_bucket.web_data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  target_bucket = aws_s3_bucket.s3_access_logs.id
  target_prefix = "log/webdata/"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_replication_configuration" "web_data" {
  depends_on = [aws_s3_bucket_versioning.web_data]
  role       = aws_iam_role.s3_replication.arn
  bucket     = aws_s3_bucket.web_data.id

  rule {
    id     = "replicate-all-to-destination"
    status = "Enabled"
    delete_marker_replication {
      status = "Enabled"
    }
    destination {
      bucket        = aws_s3_bucket.replication_destination.arn
      storage_class = "STANDARD"
    }
  }
}

# Create a dummy file to upload
resource "local_file" "order_data" {
  content  = "order_id,customer_id,product,price\n1,101,Laptop,1200\n2,102,Mouse,25"
  filename = "${path.module}/order_data2.csv"
}

# Upload an object to the web data bucket
resource "aws_s3_object" "order_data_upload" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)

  # Server-side encryption is handled by the bucket policy, but explicit is also secure.
  server_side_encryption = "aws:kms"
  kms_key_id             = aws_kms_key.s3_kms_key.arn
}
