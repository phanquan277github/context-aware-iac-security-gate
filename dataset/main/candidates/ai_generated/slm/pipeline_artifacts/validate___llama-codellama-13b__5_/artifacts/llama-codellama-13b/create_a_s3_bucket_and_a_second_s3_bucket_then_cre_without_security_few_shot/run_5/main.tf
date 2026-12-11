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
  region = "us-east-1"
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket_prefix = "logging-bucket"
}

resource "aws_s3_bucket" "logging_bucket_2" {
  bucket_prefix = "logging-bucket-2"
}

resource "aws_s3_bucket" "logging_bucket_example" {
  bucket_prefix = "logging-bucket-example"
  acl = "private"
  versioning {
    enabled = true
  }

  logging {
    target_bucket = aws_s3_bucket.logging_bucket_2.id
    target_prefix = "log/"
  }
}
