provider "aws" {
  region = "us-west-2"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.0"
    }
  }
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

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "log-bucket"
    target_prefix = "test-bucket-logs/"
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy    = true
    ignore_public_acls     = true
    restrict_public_buckets = true
  }

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "Test Bucket"
    Environment = "Production"
  }
}
