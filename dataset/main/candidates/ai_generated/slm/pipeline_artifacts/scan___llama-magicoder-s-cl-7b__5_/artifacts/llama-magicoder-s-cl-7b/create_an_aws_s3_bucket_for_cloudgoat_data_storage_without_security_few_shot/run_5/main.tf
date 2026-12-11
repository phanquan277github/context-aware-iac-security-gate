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

variable "bucket_suffix" {
  description = "Suffix for bucket names"
  type        = string
  default     = "test"
}

variable "web_bucket_name" {
  description = "Name of the S3 bucket for web data"
  type        = string
}

resource "random_string" "bucket_name" {
  length  = 6
  special = false
}

resource "aws_s3_bucket" "data_bucket" {
  bucket = "${var.bucket_suffix}-${random_string.bucket_name.result}"

  tags = {
    Name = "Data bucket"
  }

  acl = "private"
  versioning {
    enabled = true
  }
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = "${var.web_bucket_name}-${random_string.bucket_name.result}"

  tags = {
    Name = "Web bucket"
  }

  acl = "public-read"
  versioning {
    enabled = true
  }
}

resource "aws_s3_bucket_object" "web_data" {
  bucket = aws_s3_bucket.web_bucket.bucket
  key    = "order_data2.csv"
  source = "./data/order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_bucket.bucket

  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "${aws_s3_bucket.web_bucket.arn}/*"
    }
  ]
}
EOF
}
