# Create an AWS S3 bucket
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
  acl    = "public-read"
  region = "us-west-2"

  # Create an S3 bucket policy denying access from a specific IP address
  bucket_policy = jsonencode({
    "Version": "2012-10-17",
    "Statement": [
      {
        "Sid": "1",
        "Effect": "Deny",
        "Principal": "*",
        "Action": "s3:*",
        "Condition": {
          "IpAddress": {
            "aws:SourceIp": "<SPECIFIC_IP>"
          }
        },
        "Resource": "arn:aws:s3:::my_bucket/*"
      }
    ]
  })
}

# Create an S3 bucket
output "bucket_domain_name" {
  value = aws_s3_bucket.my_bucket.bucket_domain_name
}
<|im_end|>
