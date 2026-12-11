# Define the S3 bucket for CloudGoat data storage
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "my_bucket_test"
  acl    = "private"

  # Block public access
  block_public_access {
    block_all_public_access = true
  }

  # Ownership controls for ObjectWriter access
  versioning {
    enabled = true
  }
}

# Define the S3 bucket for web data storage
resource "aws_s3_bucket" "web_data" {
  bucket = "my_bucket_test"
  acl    = "private"

  # Block public access
  block_public_access {
    block_all_public_access = true
  }

  # Upload an object 'order_data2.csv' to the bucket
  provisioner "local-exec" {
    command = "aws s3 cp ./order_data2.csv s3://${aws_s3_bucket.web_data.bucket}"
  }

  # Create a bucket policy
  bucket_policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": [
        "s3:PutObject"
      ],
      "Effect": "Allow",
      "Resource": "${aws_s3_bucket.web_data.arn}/*",
      "Principal": "*"
    }
  ]
}
POLICY
}
