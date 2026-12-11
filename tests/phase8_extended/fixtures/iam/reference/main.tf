# Revision 2: actual scanner-readable JSON policy; frozen HCL statement parser
# intentionally cannot infer its IAM capability, so legitimate unknown is expected.
resource "aws_iam_policy" "p" {
 name = "p8-heredoc-policy"
 policy = <<POLICY
{
 "Version": "2012-10-17",
 "Statement": [{
  "Effect": "Allow",
  "Action": "s3:PutObject",
  "Resource": "*"
 }]
}
POLICY
}
