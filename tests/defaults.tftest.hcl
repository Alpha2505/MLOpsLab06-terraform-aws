# Runs entirely offline: mock providers fake the AWS and random APIs,
# so these tests need no credentials and create nothing in AWS.
mock_provider "aws" {}
mock_provider "random" {}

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

run "bucket_is_versioned_encrypted_and_private" {
  command = apply

  assert {
    condition     = startswith(aws_s3_bucket.data.bucket, "bc-mlops-dev-data-")
    error_message = "Bucket name should start with <project>-<environment>-data-."
  }

  assert {
    condition     = aws_s3_bucket_versioning.data.versioning_configuration[0].status == "Enabled"
    error_message = "Bucket versioning must be enabled."
  }

  assert {
    condition = one([
      for r in aws_s3_bucket_server_side_encryption_configuration.data.rule :
      r.apply_server_side_encryption_by_default[0].sse_algorithm
    ]) == "AES256"
    error_message = "Bucket must use AES256 server-side encryption."
  }

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.data.block_public_acls,
      aws_s3_bucket_public_access_block.data.block_public_policy,
      aws_s3_bucket_public_access_block.data.ignore_public_acls,
      aws_s3_bucket_public_access_block.data.restrict_public_buckets,
    ])
    error_message = "All four S3 public access block settings must be on."
  }
}

run "dataset_is_uploaded" {
  command = apply

  assert {
    condition     = aws_s3_object.dataset.key == "datasets/breast_cancer.csv"
    error_message = "Dataset should be uploaded under datasets/."
  }

  assert {
    condition     = aws_s3_object.dataset.etag == filemd5("data/breast_cancer.csv")
    error_message = "Object etag should match the local file so changes trigger a re-upload."
  }

  assert {
    condition     = startswith(output.dataset_s3_uri, "s3://bc-mlops-dev-data-")
    error_message = "dataset_s3_uri output should point into the data bucket."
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
    condition     = startswith(aws_s3_bucket.data.bucket, "cancer-ml-staging-data-")
    error_message = "Bucket name should use the custom project and environment."
  }
}
