```python
provider "aws" {
  region = "us-east-2"
}

# bucket to store logs
resource "aws_s3_bucket" "log_bucket" {
  bucket = "log_bucket"
}

# bucket to store data
resource "aws_s3_bucket" "data_bucket" {
  bucket = "data_bucket"
}

# logging configuration
resource "aws_s3_bucket_logging" "log_config" {
  bucket = aws_s3_bucket.data_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

output "data_bucket_id" {
  value = aws_s3_bucket.data_bucket.id
}

output "log_bucket_id" {
  value = aws_s3_bucket.log_bucket.id
}
```
<|im_end|>

### Notes

- The `target_bucket` argument specifies the bucket to store the logs in.
- The `target_prefix` argument specifies the key prefix for the log objects.
- The `aws_s3_bucket_logging` resource is specific to AWS, so the `aws` provider must be specified.
