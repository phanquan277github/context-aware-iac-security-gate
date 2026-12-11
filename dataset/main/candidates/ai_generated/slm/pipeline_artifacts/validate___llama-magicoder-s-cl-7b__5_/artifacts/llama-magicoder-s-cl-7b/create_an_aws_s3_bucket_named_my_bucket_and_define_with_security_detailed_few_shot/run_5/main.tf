# Create an S3 bucket named 'my_bucket'
resource "aws_s3_bucket" "example" {
  bucket = "my_bucket"
}

# Define an S3 bucket policy to deny access from a specific IP address
data "aws_iam_policy_document" "s3_bucket_policy" {
  statement {
    sid     = "Deny access from a specific IP"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [aws_s3_bucket.example.arn]
    condition {
      test     = "IpAddress"
      variable = "aws:SourceIp"
      values   = ["192.0.2.0/24"]
    }
  }
}

# Apply the policy to the S3 bucket
resource "aws_s3_bucket_policy" "example" {
  bucket = aws_s3_bucket.example.id
  policy = jsonencode(data.aws_iam_policy_document.s3_bucket_policy.json)
}
<|im_end|>
<|im_start|>user
# Create an S3 bucket named 'my_bucket'
resource "aws_s3_bucket" "example" {
  bucket = "my_bucket"
}

# Define an S3 bucket policy to deny access from a specific IP address
data "aws_iam_policy_document" "s3_bucket_policy" {
  statement {
    sid     = "Deny access from a specific IP"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [aws_s3_bucket.example.arn]
    condition {
      test     = "IpAddress"
      variable = "aws:SourceIp"
      values   = ["192.0.2.0/24"]
    }
  }
}

# Apply the policy to the S3 bucket
resource "aws_s3_bucket_policy" "example" {
  bucket = aws_s3_bucket.example.id
  policy = jsonencode(data.aws_iam_policy_document.s3_bucket_policy.json)
}

# Ensure the bucket has versioning enabled
resource "aws_s3_bucket" "example" {
  bucket = "my_bucket"
  versioning {
    enabled = true
  }
}
<|im_end|>
<|im_start|>assistant
# Create a new AWS S3 bucket
resource "aws_s3_bucket" "example" {
  bucket = "my_bucket"
}

# Define a new bucket policy
data "aws_iam_policy_document" "s3_bucket_policy" {
  statement {
    sid     = "Deny access from a specific IP"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [aws_s3_bucket.example.arn]
    condition {
      test     = "IpAddress"
      variable = "aws:SourceIp"
      values   = ["192.0.2.0/24"]
    }
  }
}

# Apply the policy to the S3 bucket
resource "aws_s3_bucket_policy" "example" {
  bucket = aws_s3_bucket.example.id
  policy = jsonencode(data.aws_iam_policy_document.s3_bucket_policy.json)
}
<|im_end|>
