# Create S3 bucket
resource "aws_s3_bucket" "example" {
  bucket = "mybucket"

  # Set the ownership control to be bucket owner preferred
  # The S3 bucket owner preference is only available for the bucket owner in the AWS account that contains the bucket
  bucket_owner_preferred = {
    owner_type = "Org"
  }
  
  # Create an ACL resource that depends on ownership control
  resource "aws_s3_bucket_acl" "example" {
    bucket = aws_s3_bucket.example.id
    acl    = "private"
  }

  # Include provider configuration
  provider = aws
}
<|im_end|>
In the code block above, a S3 bucket is created with a name "mybucket". The bucket owner preference is set to be the bucket owner. An ACL resource is added to the bucket that ensures the bucket is private. The provider is included as an example for certain scenarios where it needs to be defined.
