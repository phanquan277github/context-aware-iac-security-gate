provider "aws" {
  region = "us-west-1"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
  policy = jsonencode(
    {
      Version = "2012-10-17"
      Id      = "AllowAllDenyIP"
      Statement = [
        {
          Action    = "s3:*"
          Effect    = "Deny"
          Resource  = "*"
          Principal = "*"
          Condition = {
            IpAddress = {
              "aws:SourceIp" = "203.0.113.0/24"
            }
          }
        }
      ]
    }
  )
}
