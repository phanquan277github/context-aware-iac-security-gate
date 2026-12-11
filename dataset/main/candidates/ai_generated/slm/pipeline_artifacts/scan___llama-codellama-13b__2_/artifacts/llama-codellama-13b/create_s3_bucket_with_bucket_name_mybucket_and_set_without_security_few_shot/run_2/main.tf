---

### Generated Terraform Code

<!DOCTYPE html>
<html>
  <head>
    <style>
    body {
      font-family: Arial, Helvetica, sans-serif;
    }
    </style>
  </head>
  <body>
    <h1>My S3 Bucket</h1>
    <p>This bucket is private!</p>
  </body>
</html>

### Terraform Configuration

<!DOCTYPE html>
<html>
  <head>
    <style>
    body {
      font-family: Arial, Helvetica, sans-serif;
    }
    </style>
  </head>
  <body>
    <h1>My S3 Bucket</h1>
    <p>This bucket is private!</p>
  </body>
</html>

### Terraform Code

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  # Bucket ownership control
  grant {
    id          = var.bucket_owner
    permissions = ["FULL_CONTROL"]
    type        = "CanonicalUser"
  }
}

resource "aws_s3_bucket_acl" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  # Set the ACL to be private
  acl = "private"
}

output "bucket_name" {
  description = "Name of the bucket"
  value       = aws_s3_bucket.mybucket.id
}

output "bucket_arn" {
  description = "ARN of the bucket"
  value       = aws_s3_bucket.mybucket.arn
}
<|im_end|>
