provider "aws" {
  region = "<region>"
}

resource "aws_vpc" "example" {
  cidr_block       = "10.0.0.0/16"
  instance_tenancy = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true
  enable_classiclink = false
  assign_generated_ipv6_cidr_block = true
}
