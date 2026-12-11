resource "aws_ec2_instance" "example" {
  ...
  dynamic "tags" {
    for_each = local.tags
    content {
      key   = tags.key
      value = tags.value
    }
  }
  ...
}

locals {
  tags = {
    "Name" = "Example"
  }
}
