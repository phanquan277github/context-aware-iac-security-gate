resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"

  acl = "private"
  object_ownership_controls {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
}

resource "aws_s3_bucket_public_access_block" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_object" "object" {
  bucket  = aws_s3_bucket.web_data_bucket.id
  key     = "order_data2.csv"
  source  = "path_to_your_file/order_data2.csv"
  etag    = filemd5("path_to_your_file/order_data2.csv")
}

resource "aws_s3_bucket_policy" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": [
        "s3:PutObject"
      ],
      "Effect": "Allow",
      "Resource": "${aws_s3_bucket.web_data_bucket.arn}/*",
      "Principal": "*"
    }
  ]
}
POLICY
}

provider "aws" {
  region = var.aws_region
}
<|im_end|>
The above HCL code block creates an S3 bucket for storing CloudGoat data, another one for web data storage. The 'object' resource uploads the 'order_data2.csv' file to the web data bucket. The bucket policies are set to block all public access. The public access block resource is used to set the public access settings to block all public access. The S3 bucket policy is used to allow 's3:PutObject' action for all principals. 

Please replace `path_to_your_file/order_data2.csv` and `var.aws_region` with your actual file path and AWS region respectively. 

Also, make sure that the user running this code has the necessary permissions to create and manage S3 resources on your AWS account. 

Please note: Terraform does not automatically delete objects that are removed from the configuration. You will need to add explicit destroy blocks to remove resources.
