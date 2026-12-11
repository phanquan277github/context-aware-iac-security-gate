# Create the first S3 bucket
resource "aws_s3_bucket" "example_bucket1" {
  bucket = "my-bucket1"
  acl    = "private"

  # ... other configurations ...
}

# Create the second S3 bucket
resource "aws_s3_bucket" "example_bucket2" {
  bucket = "my-bucket2"
  acl    = "private"

  # ... other configurations ...
}

# Create a lambda function to copy log files to the second S3 bucket
resource "aws_lambda_function" "example_lambda" {
  filename      = "lambda_function_payload.zip"
  function_name = "example_lambda"
  role          = aws_iam_role.iam_for_lambda.arn
  handler       = "exports.exampleHandler"

  source_code_hash = filebase64sha256("lambda_function_payload.zip")

  # ... other configurations ...
}

# Set up a trigger for lambda function
resource "aws_lambda_function_event_invoke_config" "example_lambda_config" {
  function_name = aws_lambda_function.example_lambda.function_name
  qualifier     = aws_lambda_function.example_lambda.version

  # ... other configurations ...
}
