resource "aws_iam_policy" "p" {
 name = "p8-fixture-policy"
 policy = jsonencode({
  Version = "2012-10-17"
  Statement = [{
   Effect = "Allow"
   Action = "s3:GetObject"
   Resource = "arn:aws:s3:::p8-private/*"
  }]
 })
}

resource "aws_s3_bucket" "review_marker" {
 bucket = "p8-iam-control-review-marker"
}
