provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "test_bucket" {
  bucket = "test-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "access-logs-bucket"
    target_prefix = "test-bucket-logs/"
  }

  replication_configuration {
    role   = aws_iam_role.s3_replication_role.arn

    rule {
      id     = "replication_rule"
      prefix = ""

      destination {
        bucket        = aws_s3_bucket.test_bucket_replica.arn
        storage_class = "STANDARD"
      }
    }
  }
}

resource "aws_s3_bucket" "test_bucket_replica" {
  bucket = "test-bucket-replica"
  acl    = "private"
}

resource "aws_iam_role" "s3_replication_role" {
  name = "s3-replication-role"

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

resource "aws_iam_role_policy" "s3_replication_policy" {
  name = "s3-replication-policy"
  role = aws_iam_role.s3_replication_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:PutReplicationConfiguration",
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ListBucket",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionForReplication",
          "s3:PutObjectVersionAcl",
          "s3:PutObjectVersionForReplication"
        ]
        Effect = "Allow"
        Resource = [
          aws_s3_bucket.test_bucket.arn,
          "${aws_s3_bucket.test_bucket.arn}/*",
          aws_s3_bucket.test_bucket_replica.arn,
          "${aws_s3_bucket.test_bucket_replica.arn}/*"
        ]
      }
    ]
  })
}
