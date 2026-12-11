terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-west-2"  // Set your region
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "mybucket"
  acl    = "private"
  versioning {
    enabled = true
  }

  object_lock_configuration {
    object_lock_enabled = "Enabled"
    rule {
      default_retention {
        days = 30
        mode = "COMPLIANCE"
      }
    }
  }
}

output "bucket_name" {
  value = aws_s3_bucket.my_bucket.id
}
