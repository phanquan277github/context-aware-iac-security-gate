data "aws_iam_policy_document" "generated" {
 statement {
  actions = ["ec2:*"]
  resources = ["*"]
 }
}
resource "aws_iam_policy" "p" {
 name = "p8-reference"
 policy = data.aws_iam_policy_document.generated.json
}
