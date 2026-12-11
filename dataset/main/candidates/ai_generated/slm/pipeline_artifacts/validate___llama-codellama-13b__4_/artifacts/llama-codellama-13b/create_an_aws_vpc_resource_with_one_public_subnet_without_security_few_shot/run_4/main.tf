provider "aws" {
  region = "us-east-1"
}

data "aws_iam_policy_document" "s3_all_buckets" {
  statement {
    actions = [
      "s3:*",
    ]

    resources = [
      "arn:aws:s3:::*",
      "arn:aws:s3:::*/*",
    ]
  }
}

resource "aws_iam_role" "all_s3_buckets" {
  name = "all_s3_buckets"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      },
    ]
  })
}

resource "aws_iam_role_policy" "s3_all_buckets" {
  name = "s3_all_buckets"
  role = aws_iam_role.all_s3_buckets.name

  policy = data.aws_iam_policy_document.s3_all_buckets.json
}

output "role_arn" {
  value = aws_iam_role.all_s3_buckets.arn
}
