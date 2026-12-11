Use this command to initialize the Terraform project:

 terraform init

Use this command to format the Terraform code:

 terraform fmt

Use this command to validate the Terraform code:

 terraform validate

Use this command to generate the Terraform plan:

 terraform plan

Use this command to apply the generated plan:

 terraform apply

Use this command to destroy the infrastructure:

 terraform destroy

Use this command to see the documentation for a particular provider:

 terraform providers -h

Use this command to see the documentation for a particular command:

 terraform -h
<|im_end|>

provider "aws" {
  region = "us-east-1"
}

variable "bucket_name" {
  type        = string
  description = "The name of the S3 bucket to create"
}

variable "lock_mode" {
  type        = string
  default     = "GOVERNANCE"
  description = "The mode to enable for object locking"
}

variable "lock_days" {
  type        = number
  default     = 30
  description = "The number of days to retain lock on objects"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = var.bucket_name
  acl    = "private"

  versioning {
    enabled = true
  }

  object_lock_configuration {
    rule {
      default_retention {
        mode  = var.lock_mode
        days  = var.lock_days
        years = 0
      }
    }
  }
}

output "bucket_name" {
  value = aws_s3_bucket.mybucket.id
}

output "region" {
  value = aws_s3_bucket.mybucket.region
}

output "lock_mode" {
  value = var.lock_mode
}

output "lock_days" {
  value = var.lock_days
}
