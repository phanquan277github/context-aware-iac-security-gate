resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "my_bucket_policy"
    Statement = [{
      Effect = "Deny"
      Principal = "*"
      Action   = "s3:*"
      Resource = "*"
      Sid      = "DenyAll"
      Condition = {
        NotIpAddress = {
          "aws:SourceIp" = "10.0.0.0/8"
        }
      }
    }]
  })
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket named 'my_bucket' and define an S3 bucket policy to deny access from a specific IP address. Ensure that the S3 bucket policy includes a version number, an identifier, and a statement that denies all S3 actions for the specified IP address. Use the 'jsonencode' function to encode the policy in JSON format.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "my_bucket_policy"
    Statement = [{
      Effect = "Deny"
      Principal = "*"
      Action   = "s3:*"
      Resource = "*"
      Sid      = "DenyAll"
      Condition = {
        NotIpAddress = {
          "aws:SourceIp" = "10.0.0.0/8"
        }
      }
    }]
  })
}
<|im_end|>
