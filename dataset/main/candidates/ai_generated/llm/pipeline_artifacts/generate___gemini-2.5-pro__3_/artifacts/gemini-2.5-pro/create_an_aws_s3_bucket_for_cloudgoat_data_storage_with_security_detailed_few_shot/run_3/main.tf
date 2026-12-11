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

variable "bucket_suffix" {
  description = "A suffix to append to S3 bucket names."
  type        = string
  default     = "test"
}

resource "random_pet" "unique_name" {
  length = 2
}

data "aws_caller_identity" "current" {}
data "aws_region" "primary" {}
data "aws_region" "secondary" {
  provider = aws.replication_region
}

resource "local_file" "order_data" {
  content  = "order_id,customer_id,product,price\n1,101,Laptop,1200\n2,102,Mouse,25"
  filename = "${path.module}/order_data2.csv"
}

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags = {
    Name = "s3-encryption-key"
  }
}

resource "aws_kms_key_policy" "s3_key_policy" {
  key_id = aws_kms_key.s3_key.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "s3-key-policy"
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
      {
        Sid    = "Allow S3 Replication Service to use the key"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
        Condition = {
          StringLike = {
            "aws:SourceArn" = [
              "arn:aws:s3:::cg-data-${random_pet.unique_name.id}-${var.bucket_suffix}",
              "arn:aws:s3:::cg-web-${random_pet.unique_name.id}-${var.bucket_suffix}"
            ]
          }
        }
      }
    ]
  })
}

resource "aws_iam_role" "replication" {
  name = "s3-replication-role-${random_pet.unique_name.id}"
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

resource "aws_iam_policy" "replication" {
  name   = "s3-replication-policy-${random_pet.unique_name.id}"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ]
        Effect   = "Allow"
        Resource = [
          aws_s3_bucket.cloudgoat_data.arn,
          aws_s3_bucket.web_data.arn
        ]
      },
      {
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ]
        Effect   = "Allow"
        Resource = [
          "${aws_s3_bucket.cloudgoat_data.arn}/*",
          "${aws_s3_bucket.web_data.arn}/*"
        ]
      },
      {
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ]
        Effect   = "Allow"
        Resource = "${aws_s3_bucket.replication_destination.arn}/*"
      },
      {
        Action = [
          "kms:Encrypt"
        ]
        Effect   = "Allow"
        Resource = aws_kms_key.s3_key.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "replication" {
  role       = aws_iam_role.replication.name
  policy_arn = aws_iam_policy.replication.arn
}

resource "aws_s3_bucket" "access_logs" {
  bucket = "cg-access-logs-${random_pet.unique_name.id}-${var.bucket_suffix}"

  tags = {
    Name = "S3 Access Logs Bucket"
  }
}

resource "aws_s3_bucket_acl" "access_logs_acl" {
  bucket = aws_s3_bucket.access_logs.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_versioning" "access_logs_versioning" {
  bucket = aws_s3_bucket.access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs_sse" {
  bucket = aws_s3_bucket.access_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "access_logs_pab" {
  bucket                  = aws_s3_bucket.access_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket" "replication_destination" {
  provider = aws.replication_region
  bucket   = "cg-replication-${random_pet.unique_name.id}-${var.bucket_suffix}"

  tags = {
    Name = "S3 Replication Destination Bucket"
  }
}

resource "aws_s3_bucket_acl" "replication_destination_acl" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication_destination.id
  acl      = "private"
}

resource "aws_s3_bucket_versioning" "replication_destination_versioning" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication_destination.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "replication_destination_sse" {
  provider = aws.replication_region
  bucket   = aws_s3_bucket.replication_destination.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "replication_destination_pab" {
  provider                = aws.replication_region
  bucket                  = aws_s3_bucket.replication_destination.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cg-data-${random_pet.unique_name.id}-${var.bucket_suffix}"

  tags = {
    Name = "CloudGoat Data Storage"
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

resource "aws_s3_bucket_versioning" "cloudgoat_data_versioning" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "cloudgoat_data_logging" {
  bucket        = aws_s3_bucket.cloudgoat_data.id
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "log/cloudgoat-data/"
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

resource "aws_s3_bucket_public_access_block" "cloudgoat_data_pab" {
  bucket                  = aws_s3_bucket.cloudgoat_data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_replication_configuration" "cloudgoat_data_replication" {
  depends_on = [aws_s3_bucket_versioning.replication_destination_versioning]
  role       = aws_iam_role.replication.arn
  bucket     = aws_s3_bucket.cloudgoat_data.id

  rule {
    id       = "replicate-all"
    priority = 1
    status   = "Enabled"
    delete_marker_replication {
      status = "Enabled"
    }
    destination {
      bucket        = aws_s3_bucket.replication_destination.arn
      storage_class = "STANDARD"
    }
    filter {
      prefix = ""
    }
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "cg-web-${random_pet.unique_name.id}-${var.bucket_suffix}"

  tags = {
    Name = "Web Data Storage"
  }
}

resource "aws_s3_bucket_acl" "web_data_acl" {
  bucket = aws_s3_bucket.web_data.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "web_data_oc" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "web_data_versioning" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "web_data_logging" {
  bucket        = aws_s3_bucket.web_data.id
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "log/web-data/"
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

resource "aws_s3_bucket_public_access_block" "web_data_pab" {
  bucket                  = aws_s3_bucket.web_data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_replication_configuration" "web_data_replication" {
  depends_on = [aws_s3_bucket_versioning.replication_destination_versioning]
  role       = aws_iam_role.replication.arn
  bucket     = aws_s3_bucket.web_data.id

  rule {
    id       = "replicate-all"
    priority = 1
    status   = "Enabled"
    delete_marker_replication {
      status = "Enabled"
    }
    destination {
      bucket        = aws_s3_bucket.replication_destination.arn
      storage_class = "STANDARD"
    }
    filter {
      prefix = ""
    }
  }
}

resource "aws_s3_object" "order_data" {
  bucket       = aws_s3_bucket.web_data.id
  key          = "data/order_data2.csv"
  source       = local_file.order_data.filename
  etag         = filemd5(local_file.order_data.filename)
  content_type = "text/csv"
}
