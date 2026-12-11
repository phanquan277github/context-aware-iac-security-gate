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
  region     = "us-east-1"  # change if necessary
}

resource "aws_s3_bucket" "main" {
  bucket = "mybucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerPreferred"
    }
  }
}
