resource "aws_kms_key" "example" {
  description = "Example KMS Key"
}

resource "aws_iam_policy" "example" {
  name        = "example-policy"
  path        = "/"
  description = "Example policy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey",
          "kms:GenerateDataKeyWithoutPlaintext"
        ]
        Effect   = "Allow"
        Resource = aws_kms_key.example.arn
        Sid      = ""
      }
    ]
  })
}
