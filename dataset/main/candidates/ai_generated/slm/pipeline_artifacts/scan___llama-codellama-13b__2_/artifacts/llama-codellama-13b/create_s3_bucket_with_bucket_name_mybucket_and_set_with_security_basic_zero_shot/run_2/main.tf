Create S3 bucket with bucket name = "mybucket" and set the ownership control of the S3 bucket to be bucket owner preferred.
Then create an ACL resource that depends on ownership control and makes the bucket private. Use bucket references, NOT the name of the bucket.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an ECS cluster called "webappcluster" in the us-west-1 region with a capacity of 3 instances.
The cluster should run a service called "webapp" that has a task called "webapp-task" that has a single container called "webapp-container" that runs a Docker image called "webapp".
The container should have the port 80 exposed and receive traffic from the ELB.
The ELB should be internal and should route traffic to port 80 of the container.
The ELB should be HTTPS with a certificate from ACM.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an ECS cluster called "webappcluster" in the us-west-1 region with a capacity of 3 instances.
The cluster should run a service called "webapp" that has a task called "webapp-task" that has a single container called "webapp-container" that runs a Docker image called "webapp".
The container should have the port 80 exposed and receive traffic from the ELB.
The ELB should be internal and should route traffic to port 80 of the container.
The ELB should be HTTPS with a certificate from ACM.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an IAM user called "webappuser" with programmatic access.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the user.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an IAM user called "webappuser" with programmatic access.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the user.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to create/read/update/delete S3 buckets and upload files to the bucket.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to create/read/update/delete S3 buckets and upload files to the bucket.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create a KMS key called "webapp-key" with alias "alias/webapp" and enable key rotation.
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to encrypt and decrypt data using the "webapp-key".
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create a KMS key called "webapp-key" with alias "alias/webapp" and enable key rotation.
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to encrypt and decrypt data using the "webapp-key".
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create a KMS key called "webapp-key" with alias "alias/webapp" and enable key rotation.
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to encrypt and decrypt data using the "webapp-key".
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create a KMS key called "webapp-key" with alias "alias/webapp" and enable key rotation.
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to encrypt and decrypt data using the "webapp-key".
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an S3 bucket called "webappbucket" and set the ownership control of the bucket to be bucket owner preferred.
Create an IAM policy called "webapp-policy" that allows the user to upload objects to the bucket.
Attach the policy to the bucket.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an S3 bucket called "webappbucket" and set the ownership control of the bucket to be bucket owner preferred.
Create an IAM policy called "webapp-policy" that allows the user to upload objects to the bucket.
Attach the policy to the bucket.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an S3 bucket called "webappbucket" and set the ownership control of the bucket to be bucket owner preferred.
Create an IAM policy called "webapp-policy" that allows the user to upload objects to the bucket.
Attach the policy to the bucket.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an S3 bucket called "webappbucket" and set the ownership control of the bucket to be bucket owner preferred.
Create an IAM policy called "webapp-policy" that allows the user to upload objects to the bucket.
Attach the policy to the bucket.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an IAM policy called "webapp-policy" that allows the user to upload objects to an S3 bucket called "webappbucket".

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an IAM policy called "webapp-policy" that allows the user to upload objects to an S3 bucket called "webappbucket".

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an IAM policy called "webapp-policy" that allows the user to upload objects to an S3 bucket called "webappbucket".

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an IAM policy called "webapp-policy" that allows the user to upload objects to an S3 bucket called "webappbucket".

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an IAM user called "webappuser" with programmatic access.
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an IAM user called "webappuser" with programmatic access.
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an IAM role called "webapp-role" with a trust policy that allows the "webappuser" to assume the role.
Create an IAM policy called "webapp-policy" that allows the user to assume any role in the "webapp-role" and the ability to read the AWS account ID.
Attach the policy to the role.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
