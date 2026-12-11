The Terraform HCL code should match the following structure:

1. Define a KMS key with a specific description.

2. Define an S3 bucket with a specified name.

3. Configure server-side encryption for the S3 bucket using the previously defined KMS key.

4. Reference the KMS key's ARN and use the KMS algorithm for encryption.

5. Define resource blocks for each component.

6. Ensure the bucket encryption references the KMS key's ARN and uses the KMS algorithm for encryption.

Return only valid Terraform/HCL inside a single fenced code block. Do not explain the code. Include provider configuration when necessary.
<|im_end|>
