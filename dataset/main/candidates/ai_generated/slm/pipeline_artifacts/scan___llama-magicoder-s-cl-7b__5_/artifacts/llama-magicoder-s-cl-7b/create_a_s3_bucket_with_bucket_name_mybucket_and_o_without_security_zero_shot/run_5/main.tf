# Generating the HCL Code

provider "aws" {
  version = ">= 5.0"
}

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

variable "aws_region" {
  type        = string
  description = "AWS Region to deploy in"
  default     = "us-east-1"
}

resource "aws_s3_bucket" "bucket" {
  bucket = "mybucket"
  region  = var.aws_region
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}

output "bucket_name" {
  value = aws_s3_bucket.bucket.bucket
}
<|im_end|>
