resource "aws_s3_bucket" "mybucket" {
    bucket = "mybucket"
}

resource "aws_s3_bucket_acl" "mybucket" {
    bucket = aws_s3_bucket.mybucket.id
    acl    = "private"
}
