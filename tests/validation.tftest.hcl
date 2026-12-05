# Each run feeds in a bad value and expects Terraform to reject it.
mock_provider "aws" {}
mock_provider "random" {}

run "rejects_disallowed_region" {
  command = plan
  variables {
    aws_region = "eu-west-1"
  }
  expect_failures = [var.aws_region]
}

run "rejects_large_instance_type" {
  command = plan
  variables {
    instance_type = "m5.large"
  }
  expect_failures = [var.instance_type]
}

run "rejects_unknown_environment" {
  command = plan
  variables {
    environment = "test"
  }
  expect_failures = [var.environment]
}

run "rejects_bucket_unsafe_project_name" {
  command = plan
  variables {
    project_name = "My_Project"
  }
  expect_failures = [var.project_name]
}

run "rejects_invalid_cidr" {
  command = plan
  variables {
    vpc_cidr = "10.20.0.0/99"
  }
  expect_failures = [var.vpc_cidr]
}

run "rejects_subnet_larger_than_vpc" {
  command = plan
  variables {
    vpc_cidr    = "10.20.0.0/24"
    subnet_cidr = "10.20.0.0/16"
  }
  expect_failures = [aws_subnet.private]
}
