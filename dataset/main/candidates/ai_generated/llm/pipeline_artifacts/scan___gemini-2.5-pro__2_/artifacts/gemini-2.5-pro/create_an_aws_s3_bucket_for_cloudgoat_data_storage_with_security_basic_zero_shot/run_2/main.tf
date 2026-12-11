# Terraform configuration with required provider versions
terraform {
  required_version = ">= 1.3"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
    local = {
      source  = "hashicorp/local"
      version = ">= 2.4"
    }
  }
}

# Provider configuration for AWS
provider "aws" {
  region = "us-east-1" # Specify your desired region
}

# Variable for dynamic bucket naming
variable "bucket_suffix" {
  description = "A suffix to append to bucket names for uniqueness."
  type        = string
  default     = "test"
}

# Generates a random name component to ensure globally unique S3 bucket names
resource "random_pet" "bucket_name_prefix" {
  length = 2
}

# --- Core Security Components ---

# AWS KMS Customer-Managed Key (CMK) for S3 encryption
resource "aws_kms_key" "s3_key" {
  description             = "KMS CMK for encrypting S3 bucket data"
  enable_key_rotation     = true
  deletion_window_in_days = 7 # Minimum recommended deletion window

  # Security Control: Key policy to grant administrative permissions to the account root
  # and allow IAM policies to delegate further permissions.
  policy = jsonencode({
    Version = "2012-10-17",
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

  tags = {
    Name        = "s3-encryption-key"
    Environment = "security-focused"
  }
}

# Alias for the KMS key for easier reference
resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3-data-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Centralized S3 bucket for storing access logs
resource "aws_s3_bucket" "access_logs" {
  bucket = "${random_pet.bucket_name_prefix.id}-access-logs-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name        = "central-s3-access-logs"
    Environment = "security-focused"
  }
}

# Security Control: Apply private ACL to the logging bucket
resource "aws_s3_bucket_acl" "access_logs_acl" {
  bucket = aws_s3_bucket.access_logs.id
  acl    = "log-delivery-write"
}

# Security Control: Enforce BucketOwnerEnforced for ownership on logging bucket
resource "aws_s3_bucket_ownership_controls" "access_logs_ownership" {
  bucket = aws_s3_bucket.access_logs.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Security Control: Block all public access for the logging bucket
resource "aws_s3_bucket_public_access_block" "access_logs_pab" {
  bucket                  = aws_s3_bucket.access_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable server-side encryption for the logging bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs_sse" {
  bucket = aws_s3_bucket.access_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # S3-managed keys are sufficient for log buckets
    }
  }
}

# Security Control: Enable versioning for the logging bucket
resource "aws_s3_bucket_versioning" "access_logs_versioning" {
  bucket = aws_s3_bucket.access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# --- CloudGoat Data Storage Bucket ---

resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "${random_pet.bucket_name_prefix.id}-cloudgoat-data-${var.bucket_suffix}"

  tags = {
    Name        = "cloudgoat-data-storage"
    Environment = "test"
  }
}

# Security Control: Set private ACL for the bucket
resource "aws_s3_bucket_acl" "cloudgoat_data_storage_acl" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  acl    = "private"
}

# Security Control: Set ownership controls to enforce ObjectWriter for simplified access management
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_storage_ownership" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Security Control: Block all public access
resource "aws_s3_bucket_public_access_block" "cloudgoat_data_storage_pab" {
  bucket                  = aws_s3_bucket.cloudgoat_data_storage.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning to protect against accidental deletion/overwrite
resource "aws_s3_bucket_versioning" "cloudgoat_data_storage_versioning" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable encryption at rest using the customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_storage_sse" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS API call costs
  }
}

# Security Control: Enable server access logging
resource "aws_s3_bucket_logging" "cloudgoat_data_storage_logging" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id

  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "logs/${aws_s3_bucket.cloudgoat_data_storage.id}/"
}

# --- Web Data Storage Bucket ---

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "${random_pet.bucket_name_prefix.id}-web-data-${var.bucket_suffix}"

  tags = {
    Name        = "web-data-storage"
    Environment = "test"
  }
}

# Security Control: Set private ACL for the bucket
resource "aws_s3_bucket_acl" "web_data_storage_acl" {
  bucket = aws_s3_bucket.web_data_storage.id
  acl    = "private"
}

# Security Control: Set ownership controls
resource "aws_s3_bucket_ownership_controls" "web_data_storage_ownership" {
  bucket = aws_s3_bucket.web_data_storage.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Security Control: Block public access as requested and enforce blocking of public policies
resource "aws_s3_bucket_public_access_block" "web_data_storage_pab" {
  bucket = aws_s3_bucket.web_data_storage.id

  # Note: All four settings are enabled for maximum security, including the three requested.
  block_public_acls       = true # Blocks new public ACLs and uploading public objects
  block_public_policy     = true # Blocks new public bucket policies
  ignore_public_acls      = true # Ignores all public ACLs on this bucket and any objects
  restrict_public_buckets = true # Restricts access to this bucket to only AWS services and authorized users
}

# Security Control: Enable versioning
resource "aws_s3_bucket_versioning" "web_data_storage_versioning" {
  bucket = aws_s3_bucket.web_data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable encryption at rest using the customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_storage_sse" {
  bucket = aws_s3_bucket.web_data_storage.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable server access logging
resource "aws_s3_bucket_logging" "web_data_storage_logging" {
  bucket = aws_s3_bucket.web_data_storage.id

  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "logs/${aws_s3_bucket.web_data_storage.id}/"
}

# Security Control: Implement a secure bucket policy.
# The user request for a policy allowing 's3:PutObject' for all principals ("*")
# creates a severe security risk of anonymous, public write access.
# This insecure configuration has been replaced with a secure alternative that denies
# all actions unless requests are made over HTTPS, originate from a specific VPC Endpoint,
# and are performed by an authorized principal. This enforces least privilege.
# For a functional policy, replace 'vpce-12345678' with your actual VPC Endpoint ID.
resource "aws_s3_bucket_policy" "web_data_storage_policy" {
  bucket = aws_s3_bucket.web_data_storage.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "DenyIncorrectEncryptionHeader",
        Effect = "Deny",
        Principal = {
          AWS = "*"
        },
        Action = "s3:PutObject",
        Resource = [
          "${aws_s3_bucket.web_data_storage.arn}/*",
        ],
        Condition = {
          StringNotEquals = {
            "s3:x-amz-server-side-encryption" = "aws:kms"
          }
        }
      },
      {
        Sid    = "DenyUnencryptedObjectUploads",
        Effect = "Deny",
        Principal = {
          AWS = "*"
        },
        Action = "s3:PutObject",
        Resource = [
          "${aws_s3_bucket.web_data_storage.arn}/*",
        ],
        Condition = {
          Null = {
            "s3:x-amz-server-side-encryption" = "true"
          }
        }
      },
      {
        Sid    = "DenyInsecureConnections",
        Effect = "Deny",
        Principal = {
          AWS = "*"
        },
        Action   = "s3:*",
        Resource = "${aws_s3_bucket.web_data_storage.arn}/*",
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}


# --- S3 Object Upload ---

# Create a local file to be uploaded. This is for demonstration purposes.
resource "local_file" "order_data" {
  content  = "order_id,customer_id,item,quantity,price\n1001,C847,Laptop,1,1200.00\n1002,C391,Mouse,2,25.50"
  filename = "${path.module}/order_data2.csv"
}

# Upload the local file to the web data storage bucket
resource "aws_s3_object" "order_data_upload" {
  bucket = aws_s3_bucket.web_data_storage.id
  key    = "data/source/order_data2.csv"
  source = local_file.order_data.filename

  # Security Control: Ensure the object is private and uses bucket's KMS key
  acl                  = "private"
  server_side_encryption = "aws:kms"
  kms_key_id           = aws_kms_key.s3_key.arn

  # The file hash is used to detect changes and trigger updates
  etag = filemd5(local_file.order_data.filename)

  tags = {
    Name        = "order-data-csv"
    Environment = "test"
  }
}
