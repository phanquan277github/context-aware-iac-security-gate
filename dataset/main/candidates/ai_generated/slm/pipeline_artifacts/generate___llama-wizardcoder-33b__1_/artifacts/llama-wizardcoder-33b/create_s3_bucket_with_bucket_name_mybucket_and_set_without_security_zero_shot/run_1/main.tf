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
  region = "us-west-2"  # replace with your desired region
}

variable "bucket_name" {
  type        = string
  description = "The name of the S3 bucket to create"
  default     = "mybucket"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = var.bucket_name

  acl    = "private"

  force_destroy = true

  versioning {
    enabled = true
  }
}

resource "aws_s3_bucket_acl" "mybucket_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"
}
