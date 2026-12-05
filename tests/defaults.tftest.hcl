# Runs entirely offline: a mock provider fakes the AWS API,
# so these tests need no credentials and create nothing in AWS.
mock_provider "aws" {}

run "network_is_private" {
  command = apply

  assert {
    condition     = aws_vpc.main.cidr_block == "10.20.0.0/16"
    error_message = "VPC should use the default 10.20.0.0/16 CIDR."
  }

  assert {
    condition     = aws_subnet.private.cidr_block == "10.20.1.0/24"
    error_message = "Subnet should use the default 10.20.1.0/24 CIDR."
  }

  assert {
    condition     = aws_subnet.private.map_public_ip_on_launch == false
    error_message = "Subnet must not assign public IPs."
  }

  assert {
    condition     = aws_vpc_security_group_egress_rule.all_outbound.ip_protocol == "-1"
    error_message = "Security group should allow all outbound traffic."
  }
}

run "instance_is_hardened" {
  command = apply

  assert {
    condition     = aws_instance.app.instance_type == "t2.micro"
    error_message = "Default instance type should be t2.micro."
  }

  assert {
    condition     = aws_instance.app.associate_public_ip_address == false
    error_message = "Instance must not get a public IP."
  }

  assert {
    condition     = aws_instance.app.metadata_options[0].http_tokens == "required"
    error_message = "IMDSv2 (http_tokens = required) must be enforced."
  }

  assert {
    condition     = aws_instance.app.root_block_device[0].encrypted == true
    error_message = "Root volume must be encrypted."
  }

  assert {
    condition     = aws_instance.app.tags["Name"] == "bc-mlops-dev-ec2"
    error_message = "Instance Name tag should follow the <project>-<environment>-ec2 pattern."
  }
}

run "data_bucket_name_is_derived_from_account" {
  command = apply

  # Pin the mocked account ID so the expected bucket name is exact.
  override_data {
    target = data.aws_caller_identity.current
    values = {
      account_id = "123456789012"
    }
  }

  assert {
    condition     = output.data_bucket_name == "bc-mlops-dev-data-123456789012"
    error_message = "Bucket name should be <project>-<environment>-data-<account id>, matching scripts/s3_bucket.sh."
  }

  assert {
    condition     = output.dataset_s3_uri == "s3://bc-mlops-dev-data-123456789012/datasets/breast_cancer.csv"
    error_message = "dataset_s3_uri should point to datasets/<file> in the data bucket."
  }

  assert {
    condition     = aws_instance.app.tags["DataBucket"] == "bc-mlops-dev-data-123456789012"
    error_message = "EC2 instance should be tagged with the data bucket it uses."
  }
}

run "data_bucket_name_can_be_overridden" {
  command = apply

  variables {
    data_bucket_name = "my-team-ml-data"
  }

  assert {
    condition     = output.data_bucket_name == "my-team-ml-data"
    error_message = "data_bucket_name variable should override the derived name."
  }

  assert {
    condition     = aws_instance.app.tags["DataBucket"] == "my-team-ml-data"
    error_message = "EC2 DataBucket tag should use the overridden name."
  }
}

run "custom_variables_flow_through" {
  command = apply

  variables {
    project_name  = "cancer-ml"
    environment   = "staging"
    instance_type = "t3.micro"
  }

  assert {
    condition     = aws_instance.app.instance_type == "t3.micro"
    error_message = "instance_type variable should be applied."
  }

  assert {
    condition     = aws_instance.app.tags["Name"] == "cancer-ml-staging-ec2"
    error_message = "Name tags should use the custom project and environment."
  }

  assert {
    condition     = startswith(output.data_bucket_name, "cancer-ml-staging-data-")
    error_message = "Bucket name should use the custom project and environment."
  }
}
