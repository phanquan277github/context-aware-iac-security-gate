| terraform {
|   required_providers {
|     aws = {
|       source  = "hashicorp/aws"
|       version = ">= 5.0"
|     }
|   }
|
|   required_version = ">= 1.5.0"
| }
|
| provider "aws" {
|   region = "your_region"
| }
|
| resource "aws_s3_bucket" "example" {
|   bucket = "my-bucket"
| }
|
| resource "aws_s3_bucket_public_access_block" "example" {
|   bucket = aws_s3_bucket.example.id
|
|   block_public_acls = true
|   block_public_policy = true
|   ignore_public_acls = true
|   restrict_public_buckets = true
| }
