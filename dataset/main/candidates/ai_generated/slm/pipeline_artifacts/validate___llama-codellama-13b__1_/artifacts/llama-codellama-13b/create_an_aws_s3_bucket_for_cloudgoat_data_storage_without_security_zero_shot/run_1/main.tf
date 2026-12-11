# Configure AWS provider
provider "aws" {
  region = "us-east-1"
}

# Create CloudFront distribution
resource "aws_cloudfront_distribution" "this" {
  enabled         = true
  is_ipv6_enabled = true
  default_cache_behavior {
    allowed_methods  = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = local.origin_id

    forwarded_values {
      query_string = false

      cookies {
        forward = "none"
      }
    }

    viewer_protocol_policy = "allow-all"
    min_ttl                = 0
    default_ttl            = 3600
    max_ttl                = 86400
  }

  origin {
    domain_name = var.origin_domain_name
    origin_id   = local.origin_id

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only"
      origin_ssl_protocols   = ["TLSv1", "TLSv1.1", "TLSv1.2"]
    }
  }
}

# Create origin access identity for CloudFront access to S3
resource "aws_cloudfront_origin_access_identity" "this" {
  comment = "Access to the S3 bucket for ${var.origin_domain_name}"
}

# Grant S3 access to the origin access identity
resource "aws_s3_bucket_policy" "this" {
  bucket = var.origin_domain_name
  policy = data.aws_iam_policy_document.this.json
}

# IAM policy document for S3 access
data "aws_iam_policy_document" "this" {
  statement {
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.this.arn}/*"]

    principals {
      identifiers = [aws_cloudfront_origin_access_identity.this.iam_arn]
      type        = "AWS"
    }
  }
}

# S3 bucket for hosting the origin
resource "aws_s3_bucket" "this" {
  bucket = var.origin_domain_name
  acl    = "private"
}

# Local variables
locals {
  origin_id = "S3-${var.origin_domain_name}"
}
