HCL snippet:

resource "aws_s3_bucket_ownership_controls" "example" {
  bucket = aws_s3_bucket.example.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "example" {
  bucket = aws_s3_bucket.example.id
  acl    = "private"

  depends_on = [aws_s3_bucket_ownership_controls.example]
}
<|im_end|>

### Secure parameter storage

Create a secure parameter store with name "my_app_parameter" and type "SecureString".

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_start|>
HCL snippet:

resource "aws_ssm_parameter" "my_app_parameter" {
  name  = "my_app_parameter"
  type  = "SecureString"
  value = "my_secret_value"
}
<|im_end|>

### Create a secure ECR repository

Create an ECR repository with name "my_app_repository" and ensure it is private.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_start|>
HCL snippet:

resource "aws_ecr_repository" "my_app_repository" {
  name = "my_app_repository"

  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }
}
<|im_end|>

### Create a secure Lambda function

Create a Lambda function with name "my_app_function" and runtime "python3.8".
Ensure the Lambda function can only be invoked by your IAM user.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_start|>
HCL snippet:

data "aws_iam_user" "me" {
  user = "my_iam_user_name"
}

resource "aws_iam_role" "my_app_function_role" {
  name = "my_app_function_role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          AWS = data.aws_iam_user.me.arn
        }
      },
    ]
  })
}

resource "aws_lambda_function" "my_app_function" {
  filename      = "lambda_function_payload.zip"
  function_name = "my_app_function"
  role          = aws_iam_role.my_app_function_role.arn
  handler       = "index.lambda_handler"
  runtime       = "python3.8"
}
<|im_end|>

### Create a secure API Gateway

Create an API Gateway with name "my_app_gateway" and stage name "production".
Ensure the API Gateway is only accessible from your IP address.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_start|>
HCL snippet:

resource "aws_api_gateway_rest_api" "my_app_gateway" {
  name        = "my_app_gateway"
  description = "My API Gateway"
}

resource "aws_api_gateway_deployment" "my_app_gateway" {
  rest_api_id = aws_api_gateway_rest_api.my_app_gateway.id
  stage_name  = "production"
}

resource "aws_api_gateway_usage_plan" "my_app_gateway" {
  name         = "my_app_gateway_usage_plan"
  description  = "My API Gateway Usage Plan"
  api_stages {
    api_id = aws_api_gateway_rest_api.my_app_gateway.id
    stage  = aws_api_gateway_deployment.my_app_gateway.stage_name
  }
}

resource "aws_api_gateway_usage_plan_key" "my_app_gateway" {
  key_id        = "my_key"
  key_type      = "API_KEY"
  usage_plan_id = aws_api_gateway_usage_plan.my_app_gateway.id
}
<|im_end|>

### Create a secure DynamoDB table

Create a DynamoDB table with name "my_app_table" and primary key "id".
Ensure the DynamoDB table is encrypted and has access logging enabled.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_start|>
HCL snippet:

resource "aws_dynamodb_table" "my_app_table" {
  name         = "my_app_table"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  point_in_time_recovery {
    enabled = true
  }

  server_side_encryption {
    enabled = true
  }

  tags = {
    Name = "my_app_table"
  }
}

resource "aws_s3_bucket" "my_app_table_log_bucket" {
  bucket = "my_app_table_log_bucket"
  acl    = "private"
}

resource "aws_s3_bucket_policy" "my_app_table_log_bucket" {
  bucket = aws_s3_bucket.my_app_table_log_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "s3:PutObject"
        Effect = "Allow"
        Resource = "arn:aws:s3:::${aws_s3_bucket.my_app_table_log_bucket.id}/AWSLogs/${data.aws_caller_identity.current.account_id}/*"
        Principal = {
          AWS = "arn
