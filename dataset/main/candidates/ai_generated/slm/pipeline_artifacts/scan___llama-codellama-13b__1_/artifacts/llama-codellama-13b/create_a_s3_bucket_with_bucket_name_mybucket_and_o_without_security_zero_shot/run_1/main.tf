<|im_end|>
<|im_start|>hcl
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
  region = "eu-west-3"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
<|im_end|>
