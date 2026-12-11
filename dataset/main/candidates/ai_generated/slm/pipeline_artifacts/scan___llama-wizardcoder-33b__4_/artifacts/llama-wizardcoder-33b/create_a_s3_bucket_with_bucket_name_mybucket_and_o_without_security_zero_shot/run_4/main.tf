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
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  versioning {
    enabled = true
  }

  object_lock_configuration {
    rule {
      default_retention {
        mode = "COMPLIANCE"
        days = 3
      }
    }
  }
}

output "bucket_arn" {
  value = aws_s3_bucket.mybucket.arn
}

output "bucket_domain_name" {
  value = aws_s3_bucket.mybucket.bucket_domain_name
}
