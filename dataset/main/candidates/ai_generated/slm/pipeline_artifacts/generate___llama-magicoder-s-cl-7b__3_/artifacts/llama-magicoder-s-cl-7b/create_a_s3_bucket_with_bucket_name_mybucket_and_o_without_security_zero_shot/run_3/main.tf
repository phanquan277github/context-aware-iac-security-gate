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
  bucket = "mybucket"
  object_lock_configuration {
    object_lock_enabled = var.object_lock_enabled
  }
}

variable "object_lock_enabled" {
  type        = bool
  description = "Whether to enable object lock"
  default     = true
}

output "bucket_name" {
  description = "Name of the bucket"
  value       = aws_s3_bucket.example.id
}
