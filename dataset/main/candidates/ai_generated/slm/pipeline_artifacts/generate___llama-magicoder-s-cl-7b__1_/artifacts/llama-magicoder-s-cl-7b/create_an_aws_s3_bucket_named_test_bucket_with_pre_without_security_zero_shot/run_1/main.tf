terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "example" {
  bucket = "test-bucket"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  acl = "private"

  lifecycle_rule {
    abort_incomplete_multipart_upload_days = 3
  }

  prevent_destroy = true

  public_access_block {
    block_public_acls   = true
    block_public_policy = true
  }
}

output "bucket_domain" {
  description = "The domain name of the bucket"
  value        = aws_s3_bucket.example.bucket_domain
}
