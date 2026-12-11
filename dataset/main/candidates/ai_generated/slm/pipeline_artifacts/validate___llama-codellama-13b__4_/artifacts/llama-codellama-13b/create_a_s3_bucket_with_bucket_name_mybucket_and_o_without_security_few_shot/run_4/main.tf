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
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

resource "aws_s3_bucket" "main" {
  bucket = "mybucket"

  tags = {
    Name = "mybucket"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  object_lock_configuration {
    rule {
      default_retention {
        mode = "GOVERNANCE"
      }
    }
  }
}
<|im_end|>
