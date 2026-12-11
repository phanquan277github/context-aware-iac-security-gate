variable "bucket_suffix" {
  default = "test"
}

resource "aws_s3_bucket" "data_storage" {
  bucket = "data-storage-${var.bucket_suffix}"

  acl = "private"

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowObjectWriter",
      "Effect": "Allow",
      "Principal": {
        "AWS": "*"
      },
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.data_storage.id}/*"
    }
  ]
}
POLICY

  tags = {
    Name = "Data storage"
  }
}

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-storage-${var.bucket_suffix}"

  acl    = "private"

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowObjectWriter",
      "Effect": "Allow",
      "Principal": {
        "AWS": "*"
      },
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data_storage.id}/*"
    }
  ]
}
POLICY

  tags = {
    Name = "Web data storage"
  }

  public_access_block {
    ignore_public_acls      = true
    block_public_acls      = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web_data_storage.id
  key    = "order_data2.csv"
  source = "local_file_path"
}
