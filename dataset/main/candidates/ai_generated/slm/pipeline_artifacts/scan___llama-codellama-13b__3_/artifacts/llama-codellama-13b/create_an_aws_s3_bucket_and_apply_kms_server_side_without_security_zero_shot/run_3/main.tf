# Configure the AWS provider
provider "aws" {
  region = "us-east-1"
}

# Create a KMS key
resource "aws_kms_key" "example" {
  description = "Example KMS key"
}

# Create an S3 bucket with KMS server side encryption enabled
resource "aws_s3_bucket" "example" {
  bucket = "example"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

# Configure the AWS provider version constraint
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

# Configure the Terraform version constraint
terraform {
  required_version = ">= 1.5.0"
}
