# provider configuration
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

# provider configuration
provider "aws" {
  region = "us-east-1"
}

# resource configuration
resource "aws_s3_bucket" "mybucket" {
  bucket        = "mybucket"
  force_destroy = true
}

# object lock configuration
resource "aws_s3_bucket_object_lock_configuration" "mybucket_object_lock_configuration" {
  bucket = aws_s3_bucket.mybucket.id

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}

# output configuration
output "mybucket_id" {
  value = aws_s3_bucket.mybucket.id
}

# output configuration
output "mybucket_arn" {
  value = aws_s3_bucket.mybucket.arn
}

# output configuration
output "mybucket_object_lock_configuration_id" {
  value = aws_s3_bucket_object_lock_configuration.mybucket_object_lock_configuration.id
}
