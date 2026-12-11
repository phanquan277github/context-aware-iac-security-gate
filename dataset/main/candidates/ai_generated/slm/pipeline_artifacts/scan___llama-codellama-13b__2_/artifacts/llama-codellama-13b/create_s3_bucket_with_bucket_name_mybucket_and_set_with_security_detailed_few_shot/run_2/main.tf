Add a task to the project that includes the following:
- **Task**: Create an IAM policy with the name "mypolicy" and attach it to the IAM user "myuser" with the following permissions:
  - **Policy Name**: "mypolicy"
  - **Policy**:
    - **Action**: "iam:PassRole"
    - **Effect**: "Allow"
    - **Resource**: "arn:aws:iam::aws:policy/AmazonEC2ReadOnlyAccess"
- **Task**: Create an IAM policy with the name "myotherpolicy" and attach it to the IAM user "myuser" with the following permissions:
  - **Policy Name**: "myotherpolicy"
  - **Policy**:
    - **Action**: "s3:GetObject"
    - **Effect**: "Allow"
    - **Resource**: "arn:aws:s3:::mybucket/myfile.txt"

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>admin
Add a task to the project that includes the following:
- **Task**: Create a KMS key with the name "mykey" and attach it to an IAM role with the name "myrole" with the following permissions:
  - **KMS Key**: "mykey"
  - **IAM Role**: "myrole"
  - **KMS Key Policy**:
    - **Action**: "kms:Decrypt"
    - **Effect**: "Allow"
    - **Resource**: "arn:aws:kms:us-west-2:111122223333:key/1234abcd-12ab-34cd-56ef-1234567890ab"
    - **IAM Policy**:
      - **Action**: "kms:Decrypt"
      - **Effect**: "Allow"
      - **Resource**: "arn:aws:kms:us-west-2:111122223333:key/1234abcd-12ab-34cd-56ef-1234567890ab"

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
