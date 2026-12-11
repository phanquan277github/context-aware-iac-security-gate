# Terraform Version Check
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

# AWS Provider Configuration
provider "aws" {
  region = "us-west-2"
}

# Variable Declaration
variable "bucket_name" {
  type    = string
  default = "mybucket"
  description = "Name of the S3 bucket."
}

# AWS S3 Bucket
resource "aws_s3_bucket" "example" {
  bucket = var.bucket_name
  acl    = "bucket-owner-preferred"

  # AWS S3 Bucket ACL Resource
  resource "aws_s3_bucket_acl" "example" {
    bucket = aws_s3_bucket.example.id
    acl    = "private"
  }
}

# Outputs
output "bucket_name" {
  value = aws_s3_bucket.example.bucket
}
output "acl" {
  value = aws_s3_bucket_acl.example.acl
}
