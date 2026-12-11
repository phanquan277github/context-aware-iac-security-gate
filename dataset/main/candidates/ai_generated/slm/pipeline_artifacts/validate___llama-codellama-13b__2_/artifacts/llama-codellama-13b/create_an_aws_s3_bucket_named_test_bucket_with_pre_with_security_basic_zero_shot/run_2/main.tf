No public access to S3 buckets, so the public_access_block block is omitted.

resource "aws_s3_bucket" "test_bucket" {
    bucket        = "test-bucket"
    force_destroy = true

    acl    = "private"
    server_side_encryption_configuration {
        rule {
            apply_server_side_encryption_by_default {
                sse_algorithm = "AES256"
            }
        }
    }
}
<|im_end|>
