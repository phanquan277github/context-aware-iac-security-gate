resource "aws_iam_policy" "p" {
 name = "p8-multi"
 policy = jsonencode({
  Version = "2012-10-17"
  Statement = [
   {
    Effect = "Allow"
    Action = "s3:GetObject"
    Resource = "arn:aws:s3:::p8-private/*"
   },
   {
    Effect = "Allow"
    Action = "ec2:RunInstances"
    Resource = "*"
   }
  ]
 })
}
