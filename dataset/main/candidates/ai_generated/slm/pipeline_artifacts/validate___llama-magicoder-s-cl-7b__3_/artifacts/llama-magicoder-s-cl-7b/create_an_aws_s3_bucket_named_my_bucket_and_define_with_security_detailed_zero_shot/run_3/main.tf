# Define the provider
provider "aws" {
  region = "us-west-2"
}

# Define the S3 bucket
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
  # Define the bucket policy
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "s3:*"
        Effect = "Deny"
        Principal = {
          AWS = "THE_IP_TO_DENY"
        }
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*",
        ]
      },
    ]
  })
}
