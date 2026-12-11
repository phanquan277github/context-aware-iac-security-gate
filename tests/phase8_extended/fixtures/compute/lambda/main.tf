resource "aws_lambda_function" "f" {
 function_name = "p8-fixture-function"
 role = "arn:aws:iam::123456789012:role/p8-lambda"
 filename = "not-deployed.zip"
 handler = "index.handler"
 runtime = "python3.12"
}
