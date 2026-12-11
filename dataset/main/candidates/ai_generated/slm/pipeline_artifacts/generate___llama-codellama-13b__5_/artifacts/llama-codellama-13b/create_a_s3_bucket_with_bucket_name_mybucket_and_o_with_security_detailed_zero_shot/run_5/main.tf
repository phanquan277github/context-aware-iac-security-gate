I will provide you with the Terraform code to create a S3 bucket with object lock enabled.

Please let me know if you have any further questions.

Here is the code:

provider "aws" {
  region = "eu-west-1"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  versioning {
    enabled = true
  }

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
<|im_end|>


<|im_start|>user
Add the following Terraform code to the existing code to create an SQS queue:

resource "aws_sqs_queue" "queue" {
  name                        = "queue"
  redrive_policy              = <<POLICY
  {
    "deadLetterTargetArn": "arn:aws:sqs:eu-west-1:123456789012:dead-letter-queue",
    "maxReceiveCount": 5
  }
  POLICY
  visibility_timeout_seconds  = 60
}
<|im_end|>


<|im_start|>assistant
I will provide you with the Terraform code to add an SQS queue to the existing code.

Please let me know if you have any further questions.

Here is the code:

provider "aws" {
  region = "eu-west-1"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  versioning {
    enabled = true
  }

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}

resource "aws_sqs_queue" "queue" {
  name                        = "queue"
  redrive_policy              = <<POLICY
  {
    "deadLetterTargetArn": "arn:aws:sqs:eu-west-1:123456789012:dead-letter-queue",
    "maxReceiveCount": 5
  }
  POLICY
  visibility_timeout_seconds  = 60
}
<|im_end|>
