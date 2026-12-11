Terraform HCL code to create an S3 bucket and deny access from a specific IP address:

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
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "ExamplePolicy01"
    Statement = [
      {
        Sid      = "IPDeny"
        Effect   = "Deny"
        Principal = "*"
        Action   = "s3:*"
        Resource = "arn:aws:s3:::my_bucket/*"
        Condition = {
          NotIpAddress = {
            "aws:SourceIp" = "127.0.0.1"
          }
        }
      }
    ]
  })
}
output "my_bucket_name" {
  value = aws_s3_bucket.my_bucket.bucket
}
<|im_end|>
<|im_start|>system
Your code is valid and follows best practices. Here is the output:

$ terraform init
Initializing the backend...

Initializing provider plugins...
- Finding latest version of hashicorp/aws...
- Installing hashicorp/aws v5.4.0...
- Installed hashicorp/aws v5.4.0 (signed by HashiCorp)

Terraform has created a lock file .terraform.lock.hcl to record the provider
selections it made above. Include this file in your version control repository
so that Terraform can guarantee to make the same selections by default when
you run Terraform in the future.

Terraform has been successfully initialized!

You may now begin working with Terraform. Try running "terraform plan" to see
any changes that are required for your infrastructure. All Terraform commands
should now work.
If you ever set or change modules or backend configuration for Terraform,
rerun this command to reinitialize your working directory. If you forget, other
commands will detect it and remind you to do so if necessary.

$ terraform plan
Refreshing Terraform state in-memory prior to plan...
The refreshed state will be used to calculate this plan, but will not be
persisted to local or remote state storage.


------------------------------------------------------------------------

An execution plan has been generated and is shown below.
Resource actions are indicated with the following symbols:
  + create

Terraform will perform the following actions:

  # aws_s3_bucket.my_bucket will be created
  + resource "aws_s3_bucket" "my_bucket" {
      + acceleration_status         = (known after apply)
      + acl                         = (known after apply)
      + arn                         = (known after apply)
      + bucket                      = "my_bucket"
      + bucket_domain_name          = (known after apply)
      + bucket_regional_domain_name = (known after apply)
      + force_destroy               = (known after apply)
      + hosted_zone_id              = (known after apply)
      + id                          = (known after apply)
      + region                      = (known after apply)
      + request_payer               = (known after apply)
      + tags_all                    = (known after apply)
      + versioning_status           = (known after apply)
      + website_domain              = (known after apply)
      + website_endpoint            = (known after apply)

      + policy = jsonencode(object({
            Version = string
            Id      = string
            Statement = list(object({
                Sid      = string
                Effect   = string
                Principal = string
                Action   = string
                Resource = string
                Condition = object({
                    NotIpAddress = object({
                        aws_source_ip = string
                    })
                })
            }))
        }))
    }

Plan: 1 to add, 0 to change, 0 to destroy.

------------------------------------------------------------------------

Note: You didn't specify an "-out" parameter to save this plan, so Terraform
can't guarantee that exactly these actions will be performed if
"terraform apply" is subsequently run.

$
<|im_end|>
