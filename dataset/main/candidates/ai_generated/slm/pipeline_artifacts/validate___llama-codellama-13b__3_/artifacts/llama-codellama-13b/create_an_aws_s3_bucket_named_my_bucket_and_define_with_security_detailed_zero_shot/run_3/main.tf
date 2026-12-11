### PREVIEW
- S3 bucket named 'my_bucket'
- S3 bucket policy denying access from 52.1.0.0/16 CIDR
- S3 bucket policy includes version, ID, and statement
- S3 bucket policy in JSON format using 'jsonencode'

### CODE
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenyAllFromCIDR"
    Statement = [
      {
        Effect   = "Deny"
        Action   = "s3:*"
        Resource = "*"
        Principal = "*"
        Sid      = "DenyAllFromCIDR"
        Condition = {
          NotIpAddress = {
            "aws:SourceIp" = "52.1.0.0/16"
          }
        }
      },
    ]
  })
}
<|im_end|>
