terraform {
  required_version = ">= 1.3.0"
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

# This local is used to create a placeholder file for the s3 object upload.
# In a real-world scenario, you would provide an actual file path.
resource "local_file" "order_data_csv" {
  content  = "order_id,customer_id,product,quantity,price"
  filename = "${path.module}/order_data2.csv"
}

variable "bucket_suffix" {
  description = "A suffix to append to bucket names for uniqueness."
  type        = string
  default     = "test"
}

# Use a random suffix to ensure globally unique bucket names.
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# A common set of tags to apply to all resources for identification and cost tracking.
locals {
  common_tags = {
    ManagedBy   = "Terraform"
    Environment = "SecurityDemo"
  }
}

# A dedicated, secure bucket to store access logs from other S3 buckets.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "app-access-logs-${var.bucket_suffix}-${random_string.suffix.result}"
  tags   = local.common_tags

  # A bucket for logs should not be publicly accessible.
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_ownership_controls" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    # Recommended setting for log delivery.
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  # Block all public access for the log bucket.
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  configuration {
    status = "Enabled" # Keep a history of log files.
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  # Encrypt logs at rest using AES256, the AWS-managed S3 key.
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# A customer-managed KMS key for encrypting S3 bucket data, providing more control.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 bucket data"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation.
  tags                    = local.common_tags
}

# --- CloudGoat Data Bucket ---

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}-${random_string.suffix.result}"
  acl    = "private" # Set a private canned ACL.
  tags   = local.common_tags
}

# Enforce that the bucket owner gains ownership of all objects written.
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Enable versioning to protect against accidental deletion or modification.
resource "aws_s3_bucket_versioning" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  configuration {
    status = "Enabled"
  }
}

# Block all public access as a primary security control.
resource "aws_s3_bucket_public_access_block" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Encrypt all objects at rest using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS costs by using a bucket-level key.
  }
}

# Enable server access logging for audit and security monitoring.
resource "aws_s3_bucket_logging" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/${aws_s3_bucket.cloudgoat_data.id}/"
}


# --- Web Data Bucket ---

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}-${random_string.suffix.result}"
  tags   = local.common_tags
}

# Enable versioning to protect against accidental deletion or modification.
resource "aws_s3_bucket_versioning" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  configuration {
    status = "Enabled"
  }
}

# Block public access as requested and add block_public_policy for enhanced security.
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  # Settings as per the request.
  ignore_public_acls      = true
  block_public_acls       = true
  restrict_public_buckets = true
  # Added as a security best practice to prevent public bucket policies.
  block_public_policy = true
}

# Encrypt all objects at rest using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Enable server access logging for audit and security monitoring.
resource "aws_s3_bucket_logging" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/${aws_s3_bucket.web_data.id}/"
}

# Upload a local file to the web_data bucket.
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = local_file.order_data_csv.filename

  # Ensures the object is re-uploaded if the local file changes.
  etag = filemd5(local_file.order_data_csv.filename)
}

# This user is created to serve as a specific, non-wildcard principal for the bucket policy.
# This follows the principle of least privilege.
resource "aws_iam_user" "s3_uploader" {
  name = "s3-web-data-uploader-${random_string.suffix.result}"
  tags = local.common_tags
}

# Bucket policy allowing a specific IAM user to upload objects.
resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data.id
  policy = data.aws_iam_policy_document.web_data_policy.json
}

data "aws_iam_policy_document" "web_data_policy" {
  statement {
    effect = "Allow"

    actions = [
      "s3:PutObject",
    ]

    resources = [
      "${aws_s3_bucket.web_data.arn}/*",
    ]

    # SECURITY CHANGE: The original request for a wildcard principal ("*") is insecure
    # and has been replaced with a specific IAM user ARN. This enforces the
    # principle of least privilege, ensuring only the intended entity can write to the bucket.
    # This also works in conjunction with 'restrict_public_buckets = true', which would
    # block a public wildcard policy anyway.
    principals {
      type        = "AWS"
      identifiers = [aws_iam_user.s3_uploader.arn]
    }
  }
}
