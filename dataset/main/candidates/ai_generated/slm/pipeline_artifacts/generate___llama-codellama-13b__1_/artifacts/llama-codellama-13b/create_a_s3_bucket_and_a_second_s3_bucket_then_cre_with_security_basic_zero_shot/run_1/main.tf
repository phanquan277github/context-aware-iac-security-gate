resource "aws_s3_bucket_policy" "example" {
  bucket = aws_s3_bucket.example.id

  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.example.id}/accesspoint/*"
    }
  ]
}
EOF
}

resource "aws_s3_bucket_access_point" "example" {
  bucket = aws_s3_bucket.example.id
  name   = "example"
}

resource "aws_s3_bucket_access_point_policy" "example" {
  bucket = aws_s3_bucket.example.id
  name   = aws_s3_bucket_access_point.example.name

  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "${aws_s3_bucket_access_point.example.arn}/*"
    }
  ]
}
EOF
}
