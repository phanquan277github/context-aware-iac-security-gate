provider "aws" {
  version = "~> 3.31"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "example" {
  bucket = "my_bucket"

  policy = jsonencode({
    Id = "Policy1"
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DenyIPaddress"
        Action  = "s3:*",
        Effect  = "Deny",
        Resource = aws_s3_bucket.example.arn,
        Principal = {
          "AWS": ["arn:aws:iam::<IP address>:user/<username>"]
        }
      }
    ]
  })
}
