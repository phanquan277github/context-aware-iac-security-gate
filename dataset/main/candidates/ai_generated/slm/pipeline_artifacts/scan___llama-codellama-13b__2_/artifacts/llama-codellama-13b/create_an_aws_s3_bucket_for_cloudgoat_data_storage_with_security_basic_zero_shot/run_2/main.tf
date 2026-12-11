Let's go over the infrastructure you want to deploy using Terraform.

First, you want to create an S3 bucket for CloudGoat data storage. This bucket will be named "cloudgoat-data-test-[your-name]". It will have private ACLs and ownership controls for ObjectWriter access.

Next, you want to create another S3 bucket for web data storage, also with private ACLs and ownership controls for ObjectWriter access. This bucket will be named "cloudgoat-web-data-test-[your-name]".

You will upload an object "order_data2.csv" from a local file path to the web data bucket.

After that, you want to configure public access block settings for the web data bucket to ignore public ACLs, block public ACLs, and restrict public buckets.

Finally, you want to create a bucket policy allowing the "s3:PutObject" action for all principals on the web data bucket's objects.

Can you please confirm the details of what you want to deploy?
<|im_end|>
