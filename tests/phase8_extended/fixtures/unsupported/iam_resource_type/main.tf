resource "aws_iam_user_policy" "p" {
 user = "p8-fixture-user"
 policy = jsonencode({
  Version = "2012-10-17"
  Statement = [{
   Effect = "Allow"
   Action = "*"
   Resource = "*"
  }]
 })
}
