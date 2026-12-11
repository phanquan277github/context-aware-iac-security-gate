Create a Lambda function with the following properties:

1. Function name = "my-lambda"
2. Handler = "index.handler"
3. Runtime = "nodejs12.x"
4. Memory = 128
5. Timeout = 15
6. Execution role name = "my-lambda-role"
7. The function should use "my-lambda-role" as its execution role
8. The function should have "Allow API Gateway to invoke this function" permission for the role

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>implement_me
Create a CloudFront distribution with the following properties:

1. Origin domain name = "myorigin.com"
2. Default root object = "index.html"
3. Price class = "PriceClass_100" (i.e. the highest price class)
4. SSL certificate = "arn:aws:acm:us-east-1:123456789012:certificate/12345678-1234-1234-1234-123456789012"
5. A custom error response for 404 errors

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>implement_me
Create an AWS Secrets Manager secret with the following properties:

1. Secret name = "my-secret"
2. Secret value = "this is my secret"
3. Secret key = "mykey"

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>implement_me
Create an AWS SSM parameter with the following properties:

1. Name = "my-parameter"
2. Type = "String"
3. Value = "this is my parameter"

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
