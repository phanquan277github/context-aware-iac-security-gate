resource "aws_iam_role" "my-role" {
  name = "my-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "s3.amazonaws.com"
      }
    }]
  })
  tags = {
    costcenter = "my-cost-center"
    owner      = "my-owner"
  }
}

resource "aws_iam_policy" "my-policy" {
  name = "my-policy"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "s3:GetObject"
      Effect = "Allow"
      Resource = ["arn:aws:s3:::my-bucket/*"]
    }]
  })
  tags = {
    costcenter = "my-cost-center"
    owner      = "my-owner"
  }
}

resource "aws_iam_role_policy_attachment" "my-attachment" {
  role       = aws_iam_role.my-role.name
  policy_arn = aws_iam_policy.my-policy.arn
}
