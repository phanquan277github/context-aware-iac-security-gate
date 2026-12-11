Add an S3 bucket in the same region as the ALB and enable versioning.
Add an S3 bucket policy that only allows the ALB to put objects into the bucket.
Add an IAM role with policies that allow the ALB to put objects into the bucket.
Add a bucket notification configuration that triggers a Lambda function when a new object is created in the bucket.
Add a Lambda function that receives the notification and performs a specific action with the object.
<|im_end|>
<|im_start|>user
Add an S3 bucket policy that only allows the ALB to put objects into the bucket.
Add an IAM role with policies that allow the ALB to put objects into the bucket.
Add a bucket notification configuration that triggers a Lambda function when a new object is created in the bucket.
Add a Lambda function that receives the notification and performs a specific action with the object.
<|im_end|>
