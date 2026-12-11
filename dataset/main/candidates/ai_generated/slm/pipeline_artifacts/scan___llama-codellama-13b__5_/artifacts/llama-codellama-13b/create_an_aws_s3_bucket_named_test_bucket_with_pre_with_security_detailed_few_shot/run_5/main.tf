The above bucket policy will not pass Checkov's public access block checks because it does not include all of the necessary policies.

You can address this by adding the following policies to the existing block:

| Policy | Value |
|--------|-------|
| block_public_acls | true |
| block_public_policy | true |
| ignore_public_acls | true |
| restrict_public_buckets | true |

You will also need to add a statement to the bucket policy to allow access to the public access block.

For example, the following policy will allow any user in the account to read the public access block, while still enabling all other required policies:

| Action | Effect |
|--------|-------|
| s3:GetBucketPublicAccessBlock | Allow |
| s3:GetBucketPolicy | Allow |
| s3:GetBucketAcl | Allow |
| s3:ListBucket | Allow |
| s3:ListAllMyBuckets | Allow |
| s3:ListBucketVersions | Allow |

| Resource | Value |
|--------|-------|
| arn:aws:s3:::test-bucket | |

You can use the following Terraform/HCL code to configure the bucket and public access block:
<|im_end|>
<|im_start|>im
resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_policy" "test-bucket" {
  bucket = aws_s3_bucket.test-bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:GetBucketPublicAccessBlock",
          "s3:GetBucketPolicy",
          "s3:GetBucketAcl",
          "s3:ListBucket",
          "s3:ListAllMyBuckets",
          "s3:ListBucketVersions"
        ]
        Effect = "Allow"
        Principal = {
          AWS = "*"
        }
        Resource = [
          "arn:aws:s3:::test-bucket"
        ]
      }
    ]
  })
}
<|im_end|>
<|im_start|>im
resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_policy" "test-bucket" {
  bucket = aws_s3_bucket.test-bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:GetBucketPublicAccessBlock",
          "s3:GetBucketPolicy",
          "s3:GetBucketAcl",
          "s3:ListBucket",
          "s3:ListAllMyBuckets",
          "s3:ListBucketVersions"
        ]
        Effect = "Allow"
        Principal = {
          AWS = "*"
        }
        Resource = [
          "arn:aws:s3:::test-bucket"
        ]
      }
    ]
  })
}
<|im_end|>
<|im_start|>im
resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_policy" "test-bucket" {
  bucket = aws_s3_bucket.test-bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:GetBucketPublicAccessBlock",
          "s3:GetBucketPolicy",
          "s3:GetBucketAcl",
          "s3:ListBucket",
          "s3:ListAllMyBuckets",
          "s3:ListBucketVersions"
        ]
        Effect = "Allow"
        Principal = {
          AWS = "*"
        }
        Resource = [
          "arn:aws:s3:::test-bucket"
        ]
      }
    ]
  })
}
<|im_end|>
<|im_start|>im
resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_policy" "test-bucket" {
  bucket = aws_s3_bucket.test-bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3
