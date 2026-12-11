provider "aws" {
  region = "us-east-1"
}

resource "aws_iam_user" "my_user" {
  name = "my-user"
}

resource "aws_iam_access_key" "my_user" {
  user = aws_iam_user.my_user.name
}

resource "aws_iam_user_policy" "my_user" {
  name = "my-policy"
  user = aws_iam_user.my_user.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
        ]
        Effect = "Allow"
        Resource = [
          aws_s3_bucket.my_bucket.arn,
          "${aws_s3_bucket.my_bucket.arn}/*",
        ]
      },
    ]
  })
}
