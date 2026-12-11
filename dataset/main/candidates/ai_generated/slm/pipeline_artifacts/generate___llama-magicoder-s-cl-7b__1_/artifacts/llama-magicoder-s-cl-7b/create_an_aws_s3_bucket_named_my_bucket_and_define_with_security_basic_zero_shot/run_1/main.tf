# provider configuration
provider "aws" {
  region = "us-west-2"
}

# S3 bucket
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"

  # S3 bucket policy
  policy = jsonencode({
    "Version": "2012-10-17",
    "Id": "S3Policy",
    "Statement": [
      {
        "Sid": "DenyGetObject",
        "Effect": "Deny",
        "Principal": "*",
        "Action": "s3:GetObject",
        "Resource": "arn:aws:s3:::my_bucket/*",
        "Condition": {
          "IpAddress": {
            "aws:SourceIp": "1.1.1.1/32"  # specify your ip here
          }
        }
      },
    ]
  })
}
<|im_end|>
<|im_start|>assistant
The code provided is valid and creates an AWS S3 bucket named 'my_bucket' and denies access from a specific IP address.
<|im_end|>
