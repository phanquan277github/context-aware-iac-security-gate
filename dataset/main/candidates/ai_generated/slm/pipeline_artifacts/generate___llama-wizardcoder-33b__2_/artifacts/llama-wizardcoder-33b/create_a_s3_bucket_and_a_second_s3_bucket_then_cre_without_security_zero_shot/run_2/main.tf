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

variable "bucket_name_1" {
  type        = string
  description = "The name of the first S3 bucket to create."
}

variable "bucket_name_2" {
  type        = string
  description = "The name of the second S3 bucket to create."
}

resource "aws_s3_bucket" "example1" {
  bucket = var.bucket_name_1
}

resource "aws_s3_bucket" "example2" {
  bucket = var.bucket_name_2
}

resource "aws_s3_bucket_logging" "example1_logging" {
  bucket = aws_s3_bucket.example1.id

  target_bucket = aws_s3_bucket.example2.id
  target_prefix = "log/"
}
