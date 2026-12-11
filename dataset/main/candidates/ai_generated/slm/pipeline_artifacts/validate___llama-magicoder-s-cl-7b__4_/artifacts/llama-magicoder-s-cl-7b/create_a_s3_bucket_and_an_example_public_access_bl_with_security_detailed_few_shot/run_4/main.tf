# Example Terraform
provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"

  public_access_block {
    block_public_acls   = true
    block_public_policy = true
    ignore_public_acls  = true
    restrict_public_buckets = true
  }
}
<|im_end|>
<|im_start|>assistant
# The above code creates a S3 bucket with a public access block that disallows public access. 

# Checkov can be used to check for compliance with these requirements.
# Run the command below in your terminal to check the above HCL code:
# checkov -d path_to_code

# Replace 'path_to_code' with the path where you saved your S3 bucket HCL code.
# For example, if you saved your code in a folder named 's3_bucket', you would run:
# checkov -d s3_bucket

# This will return a report showing if your S3 bucket HCL code is compliant with all the security checks specified above.
<|im_end|>
