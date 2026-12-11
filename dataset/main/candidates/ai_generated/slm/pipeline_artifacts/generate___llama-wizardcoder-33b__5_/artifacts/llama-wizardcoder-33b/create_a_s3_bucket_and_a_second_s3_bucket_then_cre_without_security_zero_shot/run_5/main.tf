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
  region = "us-west-2"
}

variable "bucket_name_1" {
  type = string
  description = "The name of the first S3 bucket"
}

variable "bucket_name_2" {
  type = string
  description = "The name of the second S3 bucket"
}

resource "aws_s3_bucket" "example_1" {
  bucket = var.bucket_name_1
}

resource "aws_s3_bucket" "example_2" {
  bucket = var.bucket_name_2
}

resource "aws_s3_bucket_logging" "logging_1" {
  bucket = aws_s3_bucket.example_1.id

  target_bucket = aws_s3_bucket.example_2.id
  target_prefix = "log/"
}
