resource "aws_iam_user" "example_user" {
  name = "example-user"
}

resource "aws_iam_access_key" "example_user_key" {
  user = aws_iam_user.example_user.name
}

resource "aws_iam_user_policy" "example_user_policy" {
  name = "example-user-policy"
  user = aws_iam_user.example_user.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = ["s3:GetObject"]
      Effect = "Allow"
      Resource = ["arn:aws:s3:::example-bucket/*"]
      Sid      = ""
    }]
  })
}
