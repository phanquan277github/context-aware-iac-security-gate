S3 bucket example:

provider "aws" {
  region  = "us-east-1"
}

resource "aws_s3_bucket" "example" {
  bucket = "my-tf-test-bucket"
  acl    = "public-read"

  website {
    index_document = "index.html"
  }

  public_access_block_configuration {
    block_public_acls = true
    block_public_policy = true
  }
}
<|im_end|>
