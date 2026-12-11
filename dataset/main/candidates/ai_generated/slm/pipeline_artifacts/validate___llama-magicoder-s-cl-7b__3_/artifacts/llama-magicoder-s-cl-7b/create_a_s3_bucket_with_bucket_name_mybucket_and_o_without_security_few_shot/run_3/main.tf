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

resource "aws_s3_bucket" "main" {
  bucket = "mybucket"

  object_lock_configuration = {
    object_lock_enabled = "Enabled"
  }

  tags = {
    Name = "mybucket"
  }
}
